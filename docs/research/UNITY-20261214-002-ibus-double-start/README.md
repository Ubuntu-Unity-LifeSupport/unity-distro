# UNITY-20261214-002: ibus-daemon is started twice at session start

status: investigating; root cause of the double start found; the leftover daemon is not yet reproduced (B, 2026-12-15)

**Report.** It comes from UNITY-20261212-020 (pkg/cb-summary.md, U5CB9):
- at session start one `ibus-daemon --daemonize --xim` and one `ibus-daemon --replace --panel disable --xim` run;
- the `--replace` start appeared in 6 of 9 saved cold-boot journals before that fix and in 9 of 10 after it;
- once (U5CB9) the `--daemonize` daemon stayed in the logged-out session's scope until poweroff, so logind kept that
  session "closing". No unit or job waited on it.

## Machine

target2 from Clean-2 (restore confirmed in the guest: no `~/.dirty`), NTP synchronized, with the live stack
installed by setup.sh (logs/00-setup.txt): unity +unity19, unity-session +unity6, unity-settings-daemon +unity18,
cinnamon-session +unity12, lightdm +unity2, libgtk-nocsd0 +unity7, ibus 1.5.34~rc2-1ubuntu0.1, im-config 0.62.

Each `exec` of uid 1000, and of any ibus program, was traced from early boot with trace/execs.bt (bpftrace,
tracepoint, `-B line`), run as a system service before the display manager (trace/install.sh). The trace gives the
parent of every ibus-daemon start.

## The two launch paths

1. **im-config, from Xsession.**
   - `/etc/X11/Xsession.d/70im-config_launch` runs im-launch, which sources `/usr/share/im-config/data/21_ibus.rc`.
   - In phase 2 that runs `IBUS_ENABLE_SYNC_MODE=0 /usr/bin/ibus-daemon --daemonize --xim`.
   - The rc file skips this only when the desktop is listed in `DESKTOP_SETUP_IBUS`, which is `"GNOME"` in
     `/etc/default/im-config`. GNOME Shell starts ibus itself; Unity's `XDG_CURRENT_DESKTOP` does not match.
   - In the trace, the parent is `im-launch`. The daemon double-forks into the session's `session-N.scope`.
2. **D-Bus activation, from unity-settings-daemon's keyboard plugin.**
   - `maybe_start_ibus()` (plugins/keyboard/gsd-keyboard-manager.c, carried from GNOME's settings daemon) does
     `g_bus_watch_name (..., IBUS_SERVICE_IBUS, G_BUS_NAME_WATCHER_FLAGS_AUTO_START, ...)`. Its comment says this is
     "a sure-fire way to activate it".
   - If `org.freedesktop.IBus` has no owner yet, the session bus activates it from
     `/usr/share/dbus-1/services/org.freedesktop.IBus.service`:
     `Exec=/usr/bin/ibus-daemon --replace --panel disable --xim`.
   - In the trace, the parent is `dbus-daemon`, and the daemon runs in `user@1000.service/session.slice/dbus.service`.
   - In every activation request in the UNITY-20261212-020 journals, the requester is unity-settings-daemon.

So the double start is a race between two independent launchers: whichever reaches the bus first, the other also runs.

## Measurements (2026-12-15)

| run | how the session started | ibus-daemon starts | which one runs afterwards | old session closed | log |
|---|---|---|---|---|---|
| cold boots B1-B3, each followed by a logout (CB2, CB3) | autologin | 1: im-launch, in every boot and every next session | `--daemonize`, session scope | 2/2 | logs/05 |
| L1-L6 | `systemctl restart lightdm` with the session still running | **4 of 6 double** (L1, L2, L4, L6): dbus-daemon `--replace` and im-launch `--daemonize`, in either order | `--daemonize` in the session scope 5 times; once (L4) the activated `--replace` in dbus.service | 6/6 | logs/01, logs/02 |
| L7-L12 (later boot) | the same | **2 of 6** (L9; L12 with **two** D-Bus activations and im-launch, three starts) | `--daemonize` in the session scope 6/6, with ibus-ui-gtk3, ibus-extension-gtk3 and ibus-x11 | 6/6 | logs/07 |
| P1-P5 | user logout (`SessionManager.Logout(1)`, as in UNITY-20261212-020), then `restart lightdm` | 1 each: im-launch | `--daemonize`, session scope | 5/5, scope empty 21 s after the logout | logs/04 |

logs/03 is an invalid run: the Logout call was refused (no sudo for systemd-run), so those cycles were plain lightdm
restarts. It is kept and marked invalid.

**Findings so far.**
- The double start reproduces when the user manager's services, unity-settings-daemon among them, start the keyboard
  plugin before im-launch's daemon owns the bus name. This happened with the restart of lightdm under a running session
  and, in UNITY-20261212-020, in most cold boots.
- Whichever starts second, one of the two daemons exits soon after. In L4 the survivor is the activated one, in
  dbus.service, outside the session scope. It ran without the session's environment from Xsession and outlived the
  session until X went away.
- The leftover daemon in a closing session (U5CB9) did not occur in 11 cycles here: 6 restarts and 5 logouts.

**Next.**
1. More cold boots with the trace, to count the double start and look for the leftover in the boot order where it was
   seen.
2. Then the design options for the DC. The candidates:
   - one launcher only, by adding Unity to `DESKTOP_SETUP_IBUS` (im-config) or by not auto-starting from the keyboard
     plugin (unity-settings-daemon);
   - an ibus user unit tied to graphical-session.target.

## I1 implementation and tests (unity-settings-daemon +unity19; 2026-12-15)

**Code** (unity-settings-daemon, branch `b/UNITY-20261214-002`, on the published +unity18 `32358e4`):
- **6869492:** `maybe_start_ibus()` loses the `G_BUS_NAME_WATCHER_FLAGS_AUTO_START` watch/unwatch and its comment. That
  is all (DC condition 2). IBusBus and its connected/disconnected handlers stay.
- **c01df29:** changelog +unity19.

**Build** (build-usd, chroot 20261210, no extra packages): PASS. `make check` ran 7 test suites, all with 0 failures (the
first, idle-monitor, has 2 tests), and `check-local` ran test-keyboard-ibus-utils, which passed (DC condition 3a).

**Machine.** target2 from Clean-2, with the restore confirmed in the guest.
- The live stack: unity +unity21, unity-session +unity6, ibus 1.5.34~rc2-1ubuntu0.1, im-config 0.62.
- The exec trace service (trace/install.sh), ibus-m17n from the archive, and the built u-s-d debs, installed with dpkg
  (logs/10).

| check (DC condition) | +unity19 (I1) | +unity18 (published) | log |
|---|---|---|---|
| ibus-daemon starts, cold boots (3) | B1: 1 start, by im-launch. B2 (logs/25 reads the whole boot, including the 3 logout cycles of logs/24): 4 starts, all by im-launch, one per session. **0 D-Bus activations** in both; `--daemonize` in the session scope, with ibus-ui-gtk3 and ibus-x11. Cold boots alone do not separate the versions: before, 0/3 double here, 6/9 in UNITY-20261212-020 | before: 0/3 double on cold boots here | logs/11, 25 |
| lightdm restart under a running session (3) | **12/12 cycles: 0 D-Bus activations, exactly one daemon**, `--daemonize` in the session scope, panel and ibus-x11 running | 6 double starts in 12 cycles; once the panel-less activated daemon survived in dbus.service | logs/12; before: logs/01-02, 07 |
| source switching, xkb us and ibus m17n:ru:translit (4) | gsettings `current` (as the indicator sets it) and Super+Space switch the engine both ways. "privet" typed into an XIM xterm arrives as «привет» with the ibus source and as "privet" with xkb | - | logs/13 (13-…-noXIM is invalid: the xterm lacked XMODIFIERS) |
| lock with the ibus source active (4) | the lock (loginctl lock-session, Super+L) is light-locker's lightdm greeter on VT8, where u-s-d's keyboard plugin is off. The password typed with real keys unlocks, and the session's engine is unchanged afterwards | - | logs/14 |
| ibus-daemon killed, then `ibus-daemon -drx` (4) | nothing restarts it by itself. The new daemon is picked up through IBusBus "connected": u-s-d switches its engine both ways, typing works, and the journal shows 0 CRITICAL lines from u-s-d | (+unity18 would have re-activated a panel-less daemon) | logs/15 |
| im-config modes none and fcitx5 (5); fcitx5 5.1.19 installed from the archive for this, since im-config 0.62 has no mode for fcitx 4 | **0 ibus-daemon starts** in either mode; in fcitx5 mode im-launch starts `fcitx5 -d` | **a panel-less `--replace` daemon activated by dbus-daemon in each mode** (fcitx5 also started) | logs/22, 23 (22-…/23-…-fcitx-not-run are the first runs, in which `im-config -n fcitx` was refused and mode none ran twice) |
| logout, Logout(1) then lightdm (6) | 3/3: the old session is gone after 21 s, its scope is empty, and one daemon is in the next session | 0/5 lingering earlier (logs/04) | logs/24 |
| U5CB9 directly: `ibus-daemon --replace --panel disable --xim` against the session's `--daemonize` daemon, then logout (7) | 5 rounds: the `--daemonize` daemon is ended by `--replace` and never lingers. The started `--replace` daemon runs in the ssh session's scope (it is the test's own process) and is not part of the logged-out session. In 3 rounds the old session was gone 26 s after the logout; in 2 it was still `state=active` then (logs/16: indicator-keyboard stop timeout, below, session gone by the later check in logs/16; logs/20 round 1: lightdm, unity-session and run-systemd-session still in the scope, gone at the 100 s check in logs/20) | 4 rounds: the same, old session gone each time | logs/16, 20, 21; 18, 19 |

**Mode-none finding.** The user manager keeps `GTK_IM_MODULE=ibus` from earlier sessions (it is in the session
environment in modes none and fcitx5). So u-s-d's `is_ibus_active` is true there, and +unity18 activates ibus anyway.
DC finding 4 assumed it would not. I1 removes that.

**One unexplained stop timeout.**
- **What happened.** In the first U5CB9 round on +unity19 (logs/16), indicator-keyboard.service sat in stop-sigterm for
  90 s and was killed, so the logout took 90 s.
- **Its state.** The process's main thread was blocked in a futex; SIGTERM is handled from the main loop.
- **The run before it.** The session that preceded it was the one after the restart test, in which ibus-daemon was
  killed and `ibus-daemon -drx` was started from ssh.
- **Repeats.** It did not recur: 0 in 4 later rounds on +unity19 (including that exact sequence, logs/21) and 0 in 4 on
  +unity18. It needs a panel-less `--replace` daemon, which I1 removes from normal sessions.
- **Status.** Kept as an open residual (indicator-keyboard blocking on stop), not attributed to I1. Registered as
  UNITY-20261215-006.

**Kept ibus source in modes none and fcitx5 (C's check for DC condition 5; i1/srcmode.sh; logs/28-31, shots/srcmode-*).**
- **Scenario.** A user switched im-config away from ibus but kept `m17n:ru:translit` next to xkb us in the Unity input
  sources.
- **Method.** Each run starts a fresh session. It then:
  - selects the ibus source as the indicator does;
  - presses Super+Space twice;
  - types "privet" into a GTK entry (zenity) and into an xterm;
  - takes a screenshot of the panel.

| run | u-s-d | session env | ibus started | ibus engine | typed (GTK / xterm) | indicator | Super+Space |
|---|---|---|---|---|---|---|---|
| u18cb-none, after a cold boot in mode none (logs/30) | +unity18 | none | no | none | privet / privet | "M1" | stays on xkb |
| u19cb-none, the same procedure (logs/31) | +unity19 | none | no | none | privet / privet | "M1" | stays on xkb |
| u18cb-fcitx5 (logs/30) | +unity18 | fcitx | fcitx5 only | none | privet / privet | fcitx keyboard icon | stays on xkb |
| u19cb-fcitx5 (logs/31) | +unity19 | fcitx | fcitx5 only | none | privet / privet | fcitx keyboard icon | stays on xkb |
| u18-none/-fcitx5, stale `GTK_IM_MODULE=ibus` from earlier ibus sessions (logs/28) | +unity18 | ibus (stale) | dbus-daemon activates `--replace --panel disable` twice, and both exit ("Unable to connect to ibus") | none | privet / privet | "M1" | toggles 0/1, without effect |
| u19-none/-fcitx5, stale `GTK_IM_MODULE=fcitx` after a boot in mode fcitx5 (logs/29) | +unity19 | fcitx (stale) | no | none | privet / privet | absent in none (indicator-keyboard looks for fcitx), fcitx icon in fcitx5 | stays on xkb |

**Result.**
- **Same starting state.** The two versions behave the same: the ibus source does not work and never did in these
  modes, and the user sees the same indicator.
- **Stale environment.** Differences arise only from the user manager's stale environment (UNITY-20261215-007).
  - With stale `ibus`, +unity18's activated panel-less daemons exit again without making the source work.
  - With stale `fcitx`, the indicator is absent in mode none on +unity19. The cause is the environment, not I1: no ibus
    is involved, and +unity18 with the same stale value was not measured.
- **Regression?** None found. The ibus source in a non-ibus mode is broken on both versions; that is
  UNITY-20261215-007's territory.
- **Not a matched pair.** The two stale rows above are not a matched pair: +unity19 was not run with a stale
  `GTK_IM_MODULE=ibus`. The code covers it:
  - `maybe_start_ibus()` is called only when `is_ibus_active` (gsd-keyboard-manager.c:1333);
  - `is_ibus_active` is true only for `GTK_IM_MODULE=ibus` (line 2423);
  - so with a stale `ibus` value, +unity19 reaches `maybe_start_ibus()`, but starts nothing, since the watch is gone.
- **Residual (DC round 2).** On +unity18 with a stale `ibus` value, an activated panel-less daemon that happened to
  survive (as once in dbus.service in the restart cycles) could make a kept ibus source type, without a candidate
  window. +unity19 deliberately does not: in im-config mode none or fcitx5 nothing starts ibus. A user who wants ibus
  sets im-config mode ibus.
- **The missing indicator** under a stale `fcitx` value is evidence for UNITY-20261215-007, not for this change.

**Engine fetches on reconnect (DC condition 4).**
- Method: i1/fetch.bt and i1/fetchcount.sh, with the build's dbgsym installed, put uprobes on the plugin's static
  `clear_ibus`, `fetch_ibus_engines` and `fetch_ibus_engines_result`. Two rounds of the restart test ran under it.
- Result (logs/26): each round shows exactly 1 `clear_ibus`, 1 `fetch_ibus_engines` and 1 result.
- So the handlers are not doubled across reconnects. logs/26-…-invalid-address is a first attempt in which bpftrace could
  not resolve raw offsets.

**lightdm warning.** From L4 of logs/12 on, `systemctl restart lightdm` printed "The unit file … of lightdm.service changed
on disk". The cause was not found:
- no system daemon-reload and no package change happened in the cycle window (dpkg.log);
- lightdm.service is from 2026-09-29 and display-manager.service from setup, both before the boot;
- after a reboot `NeedDaemonReload=no`.
It did not affect the cycles: each one got a fresh session, checked by its own results. The checks are in logs/27.

**Not covered.** The Region panel of unity-control-center still auto-starts ibus when opened (UNITY-20261215-005).
