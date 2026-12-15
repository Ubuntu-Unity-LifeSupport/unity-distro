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

**Build** (build-usd, chroot 20261210, no extra packages): PASS. `make check` passed 2/2, and `check-local` ran
test-keyboard-ibus-utils, which passed (DC condition 3a).

**Machine.** target2 from Clean-2, with the restore confirmed in the guest.
- The live stack: unity +unity21, unity-session +unity6, ibus 1.5.34~rc2-1ubuntu0.1, im-config 0.62.
- The exec trace service (trace/install.sh), ibus-m17n from the archive, and the built u-s-d debs, installed with dpkg
  (logs/10).

| check (DC condition) | +unity19 (I1) | +unity18 (published) | log |
|---|---|---|---|
| ibus-daemon starts, cold boots (3) | B1, B2: 1 start each, by im-launch; **0 D-Bus activations**. `--daemonize` in the session scope, with ibus-ui-gtk3 and ibus-x11 | before: 0/3 double on cold boots here, 6/9 in UNITY-20261212-020 | logs/11, 25 |
| lightdm restart under a running session (3) | **12/12 cycles: 0 D-Bus activations, exactly one daemon**, `--daemonize` in the session scope, panel and ibus-x11 running | 6 double starts in 12 cycles; once the panel-less activated daemon survived in dbus.service | logs/12; before: logs/01-02, 07 |
| source switching, xkb us and ibus m17n:ru:translit (4) | gsettings `current` (as the indicator sets it) and Super+Space switch the engine both ways. "privet" typed into an XIM xterm arrives as «привет» with the ibus source and as "privet" with xkb | - | logs/13 (13-…-noXIM is invalid: the xterm lacked XMODIFIERS) |
| lock with the ibus source active (4) | the lock (loginctl lock-session, Super+L) is light-locker's lightdm greeter on VT8, where u-s-d's keyboard plugin is off. The password typed with real keys unlocks, and the session's engine is unchanged afterwards | - | logs/14 |
| ibus-daemon killed, then `ibus-daemon -drx` (4) | nothing restarts it by itself. The new daemon is picked up through IBusBus "connected": u-s-d switches its engine both ways, typing works, and the journal shows 0 CRITICAL lines from u-s-d | (+unity18 would have re-activated a panel-less daemon) | logs/15 |
| im-config modes none and fcitx (5) | **0 ibus-daemon starts** in either mode | **a panel-less `--replace` daemon activated by dbus-daemon in each mode** | logs/22, 23 |
| logout, Logout(1) then lightdm (6) | 3/3: the old session is gone after 21 s, its scope is empty, and one daemon is in the next session | 0/5 lingering earlier (logs/04) | logs/24 |
| U5CB9 directly: `ibus-daemon --replace --panel disable --xim` against the session's `--daemonize` daemon, then logout (7) | 5 rounds: the `--daemonize` daemon is ended by `--replace` and does not linger. The old session is gone, and no ibus-daemon is left | 4 rounds: the same | logs/16, 20, 21; 18, 19 |

**Mode-none finding.** The user manager keeps `GTK_IM_MODULE=ibus` from earlier sessions (it is in the session
environment in modes none and fcitx). So u-s-d's `is_ibus_active` is true there, and +unity18 activates ibus anyway.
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

**Not covered.** The Region panel of unity-control-center still auto-starts ibus when opened (UNITY-20261215-005).
