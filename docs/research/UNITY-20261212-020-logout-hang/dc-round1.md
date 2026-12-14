# Design Challenger, round 1 (2026-12-14)

An ephemeral general-purpose subagent, read-only. It had DESIGN.md round 1, the card and logs, unity at 7731ca81,
unity-session, and the compiz source (packages/compiz, unity/resolute +unity2). During the review C's additions were
passed on: list compiz's exit-1 paths, the crash/selection race, and a distinct-exit-code alternative.

VERDICT: APPROVE WITH CONDITIONS

1. **Blocking: X loss under a fully started compiz was untested.** In every CB trace, compiz was still starting up
   when X went away. After `gtk_init_check` (unityshell.cpp:4723), GDK's X IO error handler replaces Xlib's. compiz is
   also known to crash during teardown (A2: an ordinary SIGTERM stop ended `code=dumped 11/SEGV`). If such a compiz
   ended with a signal on X loss, O1 would not stop the restart.
   - **Condition:** restart lightdm under a session at least 60 s old, 5 times or more, and record exit 1 against
     dumped.
   - **Fallback if any run is dumped:** a handler that calls `_exit(1)`, installed after the plugins load
     (src/main.cpp:258).
2. **compiz exits with status 1 when:**
   - `manager.init()` fails (main.cpp:258-259): couldn't open display, no sync extension or other setup failure,
     "already has a window manager" without --replace, the selection not acquired, another WM running;
   - `execvp` fails after SIGHUP (main.cpp:265-268);
   - the X IO error handler (Xlib's or GDK's) runs;
   - the crashhandler plugin is enabled (it is not by default).
   **It does not exit 1** on a plugin load or init failure (it continues), on ccsm profile changes, or on
   `--replace` (the old instance exits 0).
   **Does today's restart rescue the user?** In each of these cases X is gone, or another WM owns the screen, or the
   setup is broken. The one rescue case is a crash racing the WM selection. The kernel closes the dead process's X
   socket before systemd reaps it, and RestartSec plus ExecStartPre take about 0.8 s, so this race is possible but
   unlikely. Today it costs one more restart; with O1 it would leave no shell until the next login.
3. **A distinct exit code is not better.** GDK replaces compiz's handler, and the CB2-type case (connected to the new
   X, then blocked) would be missed. Keep it only as the fallback in point 1.
4. **ExecStartPre is unaffected**, because RestartPreventExitStatus applies to the main process only.
5. **The next session brings unity7 back.** CB3 is an O1-shaped trace, and run-systemd-session resets failed PartOf
   units. A user left at the greeter keeps a harmless failed unity7.
6. **Other units also exit 1 and are restarted** (panel, u-s-d, bamf, indicator-keyboard). Condition: test 1 passes
   only if *no* unit reaches stop-sigterm.
7. **O2:** take `TimeoutStopSec=` at 15-20 s. Measure the Stopping→Stopped interval under load.
8. **Placement is fine**, but use a more specific file name, e.g. `50-unity-session-no-restart-on-x-loss.conf`, to
   avoid a future dpkg conflict with unity.
9. **Tests:** SEGV ×10, 2-3 of them while locked (VT8), with "already has a window manager" and NRestarts checked; the
   test of point 1; the property check.

## Owner's tests of the conditions (prototype /etc drop-in on target2, removed by the Clean-2 restore)

| condition | test | result |
|---|---|---|
| 1 (blocking) | `restart lightdm` under a compiz at least 60 s old, ×5 (logs/09, logs/proto/xloss-*) | **5/5 `code=exited, status=1/FAILURE`**, none dumped; no auto-restart; no unit at stop-sigterm; the new session's unity7 up 8-10 s after the restart |
| 9 / C point 2 | kill -SEGV ×10, 3 of them with the session locked (logs/08) | **10/10 `code=dumped 11/SEGV`** and restarted (NRestarts 1→10), compiz running 2-5 s later; no "already has a window manager", no exit 1; after the locked crashes the unlock worked and the desktop was back |
| 7 / C O2 | Logout at compiz age 10 s, ×5 (logs/10, 10b) | unity7 stopped 0.15-0.38 s after its target stopped (no "Stopping" line is logged; the interval runs from "Stopped target unity-session.target" to "Stopped unity7.service"); no stop-sigterm timeouts |
| property check | `systemctl --user show unity7` | RestartPreventExitStatus=1, TimeoutStopUSec=15s, from the /etc drop-in |
