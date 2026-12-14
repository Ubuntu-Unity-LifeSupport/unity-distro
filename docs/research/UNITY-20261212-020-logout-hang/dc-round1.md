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
| 1 (blocking) | `restart lightdm` under a compiz at least 60 s old, ×5 (logs/09; the exit lines of all five runs in logs/09c, re-read from the full journal of that boot because logs/09's window missed them in runs 1, 2 and 5) | **5/5 `code=exited, status=1/FAILURE`**, none dumped; no auto-restart; no unit at stop-sigterm; the new session's unity7 up 7.6-10.2 s after the restart |
| 9 / C point 2 | kill -SEGV ×10: 7 unlocked (logs/08 runs 1-7), 3 locked with the lock state recorded in the script (logs/08b, proto/segv-locked.sh) | **10/10 `code=dumped 11/SEGV`** and restarted, compiz running 2-5 s later; no "already has a window manager", no exit 1; locked runs: LockedHint=yes and VT 8 before and after the crash, after the console unlock LockedHint=no, VT 7, unity7 active |
| 7 / C O2 | Logout at compiz age 10 s, ×5 (logs/10, re-read in logs/10c) | runs 1-4: unity7 stopped 0.146-0.380 s after its target stopped (no "Stopping" line is logged; the interval runs from "Stopped target unity-session.target" to "Stopped unity7.service"); run 5: how unity7 ended is not recorded (only its "Consumed" line, 0.03 s before the target stopped); no stop-sigterm timeouts |
| property check | `systemctl --user show unity7` (logs/11) | RestartPreventExitStatus=1, TimeoutStopUSec=15s, from the /etc drop-in |

## Confirmation note (2026-12-14)

C asked the DC for a short confirmation instead of a full round 2. The first read of logs/08-10 returned CONDITIONS
NOT MET: the logs showed 2 of the 5 X-loss exits, no property check, and no lock state tied to a run. The owner
closed those gaps with logs/09c, 11 and 08b (3 new locked runs), and with logs/10c for the stop runs. The DC
checked 09c and 10c against the full journal and returned:

CONFIRMATION: CONDITIONS MET. Condition 1: 5/5 `code=exited, status=1`, no unity7 restart, no stop-sigterm in the
boot. Condition 9: 7 unlocked and 3 locked runs dumped and restarted, no "already has a window manager", no exit 1,
the unlock worked. Condition 7: 4 intervals of 0.146-0.380 s, no stop-sigterm. Property check: met. Not blocking:
the end of stop run 5 is not recorded; the locked runs ran in a later user manager than logs/08.

Design review result: APPROVE (conditions met).

## DC note on option (c): a stop timeout for unity-panel-service (2026-12-14)

**Why.** The smoke test of the gated build (pkg/gate-smoke.txt, pkg/gate-smoke-panel.txt) found the original mechanism
in unity-panel-service. After an X loss, unity's `Restart=on-failure` restarted it 3 times. The third instance blocked
in a synchronous gvfs-metadata activation, ignored SIGTERM, and was SIGKILLed at 90 s. The next desktop came 96 s
after the X loss.

**C's decision.** Option (c) now: a second drop-in from unity-session for `unity-panel-service.service`, with only
`TimeoutStopSec=15s` and the restart behaviour unchanged. The exit-code change goes to UNITY-20261214-001.

**A.** No conflict with A's work.

**DC verdict: APPROVE WITH CONDITIONS.**

1. **No normal stop needs more than 15 s.**
   - On SIGTERM the panel only clears its indicators in memory and quits, and saves nothing (`services/panel-main.c`
     434-441 and 503-512; `services/panel-service.c` 1155-1186 and 151-194).
   - Its one synchronous D-Bus call, `emit_upstart_event`, returns at once under systemd.
   - The SIGTERM handler runs in the GLib main loop. When that loop is stuck in a synchronous call, only SIGKILL ends
     the process.
   - Measured normal stops: 0.18-1.90 s over 20 logouts (arms A and B).
2. **The drop-in covers only `unity-panel-service.service`.**
   - `unity-panel-service-lockscreen.service` is a separate unit file (`services/CMakeLists.txt` 72 and 76), with no
     alias and no template.
   - `unity-panel-service.service.d/` applies only to its exact name. A prefix directory such as
     `unity-panel-.service.d/` would catch both units and must not be used.
   - The lockscreen panel can hang the same way only if X is lost while the screen is locked. That goes to
     UNITY-20261214-001.
3. **No interaction makes 15 s wrong.** Neither unit has ExecStop, and KillMode is control-group. The panel is
   `After=unity7.service`, so the worst case for the two stops back to back is 15 + 15 s, against 90 s before. A stop
   timeout does not trigger Restart=.

**Conditions:**
- (i) DropInPaths and TimeoutStopUSec=15s are shown for `unity-panel-service.service`, and the drop-in is absent from
  `unity-panel-service-lockscreen.service`;
- (ii) the X-loss smoke test is repeated: the panel is killed no later than about 15 s after its stop begins, the next
  desktop comes well under 96 s, and there is no Scheduled restart after the kill;
- (iii) the lockscreen panel's 90 s stop timeout is recorded in UNITY-20261214-001.
