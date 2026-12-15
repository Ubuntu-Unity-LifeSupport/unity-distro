# UNITY-20261212-022: apps launched through Unity die with compiz

status: U1 implemented (unity +unity21, source 340dcc8b on b/UNITY-20261212-022-u21), gate build checked on target2, Verifier PASS (B, 2026-12-15)

**Report.** It comes from UNITY-20261202-001, on stock unity:
- applications launched from the launcher or the dash run in the cgroup of `unity7.service`;
- `systemctl --user restart unity7.service` killed an xterm that had been launched from the dash.

**C's request.**
1. Measure on the live stack, after unity-session +unity5, which launch paths end up in which cgroup, and what a
   compiz SEGV does to the apps.
2. Check how GNOME handles this.
3. Write a design with options for the DC, including logout cleanup.

## Machine

target2 came from Clean-2 with the live Unity stack (setup.sh, setup.log):
- unity +unity19, unity-session +unity5, cinnamon-session +unity12, lightdm +unity2, libgtk-nocsd0 +unity7;
- ibus 1.5.34~rc2-1ubuntu0.1;
- GLib 2.88.0-1ubuntu0.1, systemd 259.5-0ubuntu3.4.

Launches were made the way a user makes them, with xdotool keys and clicks. Each census ran on a fresh cold boot, with
compiz at least 60 s old. Crashes used an ordinary `kill -SEGV` of compiz, as in UNITY-20261202-001.

## 1. Launch paths, cgroups, and a compiz crash (logs/01, logs/02)

`unity7.service`: `KillMode=control-group`, `Restart=on-failure`, `PartOf=graphical-session.target`, and
`TimeoutStopSec=15s` since +unity5. When compiz dies, the unit fails and its whole cgroup is stopped (SIGTERM, then
SIGKILL) before the restart. No per-process line is logged.

| launch path | where the app runs | after the compiz SEGV |
|---|---|---|
| launcher icon (LibreOffice Writer: oosplash, soffice.bin) | `app.slice/unity7.service` | **killed** |
| dash application result (xterm; mate-calc; Files, i.e. a new nemo process) | `app.slice/unity7.service` | **killed** (3 of 3) |
| an app opened by such an app (`gio open file` typed in the dash-launched xterm, giving LibreOffice Writer) | `app.slice/unity7.service`, inherited | **killed** |
| Alt+F2 command (`xterm -T altf2`) | `session.slice/dbus.service`, run by a dash scope daemon | survived |
| Ctrl+Alt+T (gnome-terminal, D-Bus activated) | `app-org.gnome.Terminal.slice/gnome-terminal-server.service` | survived |
| programs started inside gnome-terminal (an xterm and its children) | gnome-terminal's own `vte-spawn-*.scope` | survived (logs/02-census-C2-invalid.txt, an invalid run of the dash test that shows this path) |
| D-Bus-activated helpers (portals, permission store, dash scope daemons) | their own units in `session.slice` / `app.slice` | survived |

**Counts.**
- C1: 7 application processes in unity7.service, 0 survived; the 4 in other units survived. Transient image helpers
  (bwrap, glycin) are left out.
- C3: 8 application processes in unity7.service (mate-calc, xterm, LibreOffice, nemo and their helpers), 0 survived;
  the 7 D-Bus and portal helpers survived.

**Result.** Everything a user opens from Unity's launcher or dash, and everything those apps open in turn, lives and
dies with compiz. Since UNITY-20261202-001, a compiz crash restarts unity7 by design, so every such crash closes those
apps without saving. The same happens on any `systemctl --user restart unity7`.

Each fresh session has a new compiz, so at logout these apps are stopped with unity7 through
`PartOf=graphical-session.target`. Logout cleanup works today, at the price above.

## 2. How others do it (research subagent, 2026-12-14; sources in DESIGN.md)

- **GLib 2.88 does nothing by itself.** `GDesktopAppInfo` has no systemd code. It emits `launched` with the child pid
  (gdesktopappinfo.c 3157) and the D-Bus signal `org.gtk.gio.DesktopAppInfo.Launched`.
- **GNOME Shell 50** connects every launch context's `launched` signal to `gnome_start_systemd_scope(app_id, pid)`
  (shell-global.c 1176). That function lives in libgnome-desktop 44.5, gnome-systemd.c:
  - it calls `StartTransientUnit` with `app-gnome-<id>-<pid>.scope`, `PIDs=[pid]`, `CollectMode=inactive-or-failed`
    and a 1 s timeout;
  - the move happens after the spawn, so a child that forks before it stays behind. GNOME accepts this race.
- **Cinnamon** does the same with its own copy of the function in libcinnamon-desktop (cinnamon-global.c 1694), which names the units `gnome-launched-*`.
- **KDE** starts `app-<id>@<uuid>.service` units, or scopes on systemd older than 250.
- **The helper is exported and already linked.** `gnome_start_systemd_scope` is exported by libgnome-desktop-3 44.5 in
  resolute (header `gnome-systemd.h`, behind `GNOME_DESKTOP_USE_UNSTABLE_API`). Unity already links gnome-desktop-3.0
  (CMakeLists.txt 247; libgnome-desktop-3-dev in debian/control), so no new dependency is needed.
- **Logout cleanup in GNOME.** gnome-session-common installs `app-gnome-.scope.d/override.conf` with
  `PartOf=graphical-session.target`, `TimeoutStopSec=5s` and `CollectMode=inactive-or-failed`.
  - **gnome-session-common is not installed on our stack** (checked on target2), so app scopes would have no
    PartOf and would outlive the session until the user manager exits.
- **`KillMode=process` on a compositor unit has no precedent.** LP #1632386 ("unity crash and respawn kills all
  windows", 2016) expired unfixed.

## 3. Design

See DESIGN.md.

## U1 implementation and tests (test-only build t022u2; 2026-12-14)

**Code** (unity, branch `b/UNITY-20261212-022`, on the published +unity19 7731ca81):
- **c86a1919:** `unity-shared/AppLaunchContext.{h,cpp}` adds `CreateAppLaunchContext(timestamp)`.
  - It connects the context's `launched` signal to libgnome-desktop's `gnome_start_systemd_scope`, with `pid > 0`
    only and the app id, falling back to the executable.
  - The session bus is fetched once with async `g_bus_get`. Until it arrives, nullptr is passed and the library
    fetches it asynchronously, so nothing synchronous runs on compiz's main loop.
  - Every launch site uses it: dash application results, launcher icon, quicklist (libindicator), volume icon, both
    file managers' URI opening, and DashView's fallback URI activation. The last one changes from
    `gtk_show_uri_on_window` to `g_app_info_launch_default_for_uri` with our context.
- **016608fe:** `Breaks: unity-session (<< 49.4+unity6)` and `Recommends: unity-session (>= 49.4+unity6)`. This is
  C's decision instead of a new hard Depends, confirmed by the DC note.
- **1ccfbda6:** `gnome-systemd.h` has no `extern "C"` guard, so it is included inside `extern "C" { }`. The first test
  build (t022u1) failed to link without it.

**Test build.** t022u2 is a local version `+unity19~t022u2` that sorts below the live package and is never published
(u1/testbuild.sh). It was installed with dpkg on target2 over Clean-2 + the live stack + unity-session +unity6.

| test | result | log |
|---|---|---|
| 10 cold boots × 7 apps from the dash (Writer, Firefox snap, xterm, mate-calc, nemo, rhythmbox, vlc), then an ordinary kill -SEGV of compiz | **70/70 applications survive** the restart of unity7.service (before U1: 15/15 processes killed). 0 application processes in unity7.service in all 10 runs. Every non-snap app runs in its own `app-gnome-<id>-<pid>.scope`. The only processes missing afterwards are 4-6 short-lived helpers per run, already gone before their unit could be read | logs/08-survive-S1..10, logs/09 |
| Firefox (snap) placement, DC condition 6: 10 launches (3 required) | all 10 processes, main and children, stay in `snap.firefox.firefox-<uuid>.scope` every time; no app-gnome-firefox scope remains. Snap placement is unchanged | logs/09 |
| DashView fallback (DashView.cpp:1301), against the live +unity19 | **text file result:** LibreOffice Writer opens, on U1 in `app-gnome-libreoffice-writer-*.scope` and on +unity19 in unity7.service. **Folder result:** nemo opens, likewise. **File with no handler** (unknown extension, binary content): nothing opens and the dash stays open on both; U1 logs `DashView.cpp:1308 Unable to open …: no registered application`, +unity19 logs nothing. The same user-visible behaviour, plus a warning. No https or mailto results exist on this stack (no web or mail scope) | logs/10, 10b, 11 |
| launcher icon click (Writer) | `app-gnome-libreoffice-writer-<pid>.scope` | (inline, this run) |
| quicklist action "Create document" | `app-gnome-libreoffice-<pid>.scope`, named after the executable since the action has no app id. The process handed over to the running LibreOffice and exited, and its scope was collected. The new window is matched to the Writer launcher icon, which shows as running | logs/12 setup |
| logout with xterm, nemo, mate-calc and LibreOffice (unsaved text) in U1 scopes | every app-gnome scope has PartOf and 5 s from unity-session's drop-in. The end-session dialog appears, the user confirms, and the scopes of LibreOffice and mate-calc stop 0.21 s after "Stopping" (xterm and nemo exit by themselves as X goes). No app process left, 0 app-gnome units, no stop timeout | logs/12 |
| apt and dpkg with the Breaks | **(a)** unity-session +unity5 installed: `apt install` of the U1 unity upgrades unity-session to +unity6. **(b)** `dpkg -i` with +unity5 installed is refused ("unity breaks unity-session (<< 49.4+unity6)"). **(c)** with unity-session removed, unity installs without it; reinstalling unity-session gives +unity6 | logs/13 |

**The "?" launcher icon of LibreOffice's recovery dialog also appears on +unity19, so it is not caused by U1**
(C's check; u1/recovery.sh, logs/14-15, logs/shots).
- **Setup.** Writer opened from the dash file result t022text.txt, then soffice.bin killed with SIGTERM, then Writer
  launched again from the dash.
- **Which kill.** C asked for SIGKILL. With SIGKILL (logs/14) LibreOffice writes no recovery data, so no dialog
  appears, and with SIGTERM on an untitled document none appears either (logs/14b). SIGTERM with a file open
  reproduces the dialog.
- **Result.**
  - The dialog's WM_CLASS is the generic `"soffice", "Soffice"`, not `libreoffice-writer`.
  - bamf cannot map it to a desktop file, and the launcher shows it as a "?" icon.
  - This happened 3/3 on U1, with the dialog in an app-gnome scope (logs/14c, shots 14c-*), and 3/3 on the live
    +unity19, with the dialog in unity7.service (logs/15, shots 15-*).
- **Follow-up.** Pre-existing; filed as UNITY-20261214-010.

## Rebase and gated build +unity21 (2026-12-15)

**Rebase.**
- UNITY-20261201-010's unity +unity20 (aad74fdf) went live at 12:33:39Z, and U1 was rebased onto it without conflicts.
- A non-forced push could not replace the old branch, so the rebased branch is `b/UNITY-20261212-022-u21`:
  7e9619e7, b94ca1fd and 833c1139 (the three U1 commits), then e4cdfc1b (changelog +unity21).
- `b/UNITY-20261212-022` keeps the +unity19 history.

**A's lock-guard check.** The test-only build t022u3 (`+unity21~t022u3`, u1/testbuild.sh) went to A, with its sha256 in
the peer notice. A ran its lock-guard check on target-desktop: PASS, no regression against +unity20. The details are
in A's own records.

**Gate build.**
- build_sbuild.py with nux +unity3 from the live pool as build dependencies (build-deps/; the same sha256 as
  UNITY-20261201-010's gate) and chroot resolute-amd64-20261210T000000Z. Result PASS (build-gate/).
- unity deb sha256 `eb6ce7ee85096967…`.

**Checks on the gate build.** target2 from Clean-2 (restore confirmed in the guest), NTP synchronised, the live stack
(unity +unity20, unity-session +unity6) and then the gate debs with dpkg -i (gate/install.sh, logs/16; the hashes match
the manifest).

| check | result | log |
|---|---|---|
| cold boots × 7 apps from the dash, then kill -SEGV compiz | 4 boots; G1, G2, G4: **21/21 applications survive**, 0 application processes in unity7.service, Firefox in its snap scope. G3 is not counted: the dash launched nothing for the first two names (no process, no scope, no warning from Unity; the journal shows the Applications scope starting at that moment), and the five apps that did launch all survived | logs/17 |
| logout with Writer (unsaved text), xterm, mate-calc and nemo in app-gnome scopes | every scope has PartOf and 5 s from unity-session +unity6; end-session dialog confirmed; the scopes stop 0.26 s after "Stopping"; nothing left, 0 app-gnome units | logs/18 |
| apt and dpkg with the Breaks (from +unity20 / unity-session +unity5) | (a) apt upgrades unity-session to +unity6; (b) dpkg -i refused; (c) installs without unity-session, and reinstalling it gives +unity6 | logs/19 |
| DashView fallback | text file → Writer, and folder → nemo, each in its own app-gnome scope. A file with no handler: nothing opens and the dash stays open; DashView.cpp:1308 warning | logs/20 |

**The G3 launch failure is pre-existing (UNITY-20261215-004).**

In G3 the dash launched nothing for the first two names. C held the gate until this was explained.

**Method.** gate/launchtest.sh (logs/22) launches writer, firefox and xterm from the dash right after login, on cold boots. It records:
- the unit of each new process;
- screenshots before and after Return, kept in /var/tmp under neutral names;
- the journal markers for Unity's start and the first dash search.

Options:
- `AGE`: the compiz age at which the launches start;
- `QUICK`: Return 0.2 s after typing the first name;
- `LOAD`: two busy loops.

The same target2 (Clean-2 + live stack) was switched between +unity20 from the archive and the +unity21 gate debs.

**Mechanism.** It lies in code U1 does not touch; the DashView diff is only the include and `DoFallbackActivation`.
- **(a)** A Super pressed before Unity has finished starting is ignored, so the name is typed into the desktop.
  - The marker for "finished starting" is compiz's `DBus name lost 'com.canonical.Unity'` line. It comes 12-25 s after unity7 starts, later on slow boots, on both versions.
- **(b)** The dash opens, but the session's first search has not returned while the scope daemons are D-Bus-activated.
  - `DashView::OnEntryActivated` waits at most `MAX_ENTRY_ACTIVATE_WAIT_TIMEOUT` (300 ms) and then runs `ActivateFirst()` on empty results, so the Return is lost.
  - The result appears afterwards, and the dash stays open.

**Results.**

| run | version | timing | first launch |
|---|---|---|---|
| u20-1..4 | +unity20 | compiz 20 s | 4/4 launched |
| u20E-1 | +unity20 | compiz 5 s | **lost (a)**: desktop active, no process; dash first opened 16 s later |
| u20Q-1, u20Q-2 | +unity20 | Return 0.2 s after typing | launched; **lost (b)** in u20Q-2, dash open with the Writer result (shots/u20Q-2-1-post.png) |
| u21-1, u21b-1..3, u21L-1 (load) | +unity21 | compiz 20 s | 5/5 launched |
| u21-2, u21b-4 | +unity21 | compiz 20 s on slow boots (compiz at 112 s and 146 s) | **lost (b)**: dash open, spinner at Return (shots/u21b-4-1-pre.png) |
| u21Q-1, u21Q-2 | +unity21 | Return 0.2 s after typing | **lost (a)** in u21Q-1 (first dash open 18 s later) and **(b)** in u21Q-2 |

**Limits.**
- At normal timing +unity20 failed 0 of 4. No slow boot happened in that series, so it was reproduced only with forced
  timing.
- That it is the same failure rests on the shared code path, which U1 does not change, and on identical screenshots.
- The script's "dash before/after Return" column reads "open" in every run. That detection does not work, so it is
  not used.

**Excluded and artefact runs.**
- u21-3 is excluded: its "firefox" search found my own earlier screenshot file.
- In every failing run the second name also fails. That is the harness:
  - after a failure, the script sent one Escape, which only clears the dash search;
  - its next Super then closed the dash, so the name went to the desktop;
  - checked by hand with vbox send_keys.

**Changelog corrected (340dcc8b).** The Verifier pointed out that the first changelog did not carry DC condition 5 and
named Cinnamon wrongly. The entry now says:
- applications launched once compiz runs this version (normally from the next login) survive;
- applications already running, and children forked before the move, are still stopped;
- snap and flatpak placement is unchanged.
The gate was rebuilt (build-gate2).
- Its debs differ from build-gate's only in changelog.Debian.gz and in the tIME/tEXt chunks of 28 PNGs
  (gate/debdiff.sh, logs/23), so the checks above carry over.
- Smoke test on the build-gate2 debs (logs/24, logs/17-gate-survive-G5): 7/7 applications survive a compiz SEGV, and 0
  stay in unity7.service.
- Verifier round 2: PASS (verifier.md).

**Next.** Gate for 340dcc8b.
