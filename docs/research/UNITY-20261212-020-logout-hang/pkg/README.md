# Tests of unity-session 49.4+unity5 (UNITY-20261212-020, target2, 2026-12-14)

**Package.** unity-session 49.4+unity5 from build-unity5/. It is commit a13ea8c plus the changelog, on branch
`b/UNITY-20261212-020`. It ships `/usr/lib/systemd/user/unity7.service.d/50-unity-session-no-restart-on-x-loss.conf`:

```
[Service]
RestartPreventExitStatus=1
TimeoutStopSec=15s
```

**Machine.** target2 was restored to Clean-2. The restore was confirmed inside the guest: no ~/.dirty, NTP synced.
setup.sh then installed:
- the reproduction's live stack: unity +unity19, cinnamon-session +unity12, lightdm +unity2, libgtk-nocsd0 +unity7,
  unity-settings-daemon +unity18, light-locker +unity6;
- ibus 1.5.34~rc2-1ubuntu0.1;
- the built deb.

There was no /etc drop-in. The versions are in setup.log. Every machine cycle was a cold one: a guest poweroff, then
start_vm.

**Pass criterion (C).** No unit reaches a stop-sigterm timeout, and unity7 is not auto-restarted after X loss. A
compiz crash must still be restarted.

| test | runs | result | files |
|---|---|---|---|
| CB pattern (the trigger), cold boots | 10 | **10/10 by the criterion.** The boot session's unity7 exited with status 1 and was not restarted, and there were 0 stop-sigterm timeouts. result.sh: 7 closed (1.3-5.0 s), 2 slow (10.2 s, 29.1 s), 1 "hung" only by a leftover ibus-daemon in the scope. Before the fix: 9/10 hung with a 90 s SIGKILL. | cb-summary.md, cb.txt, cb-analysis.txt, journals/*U5CB* |
| arm A (Logout, then a lightdm restart once the session has left) | 10 | 10 closed, 1.12-2.41 s | arm-a.txt, journals/*U5A* |
| arm B (Logout, then a greeter login typed at the console) | 10 | 9 closed (0.47-3.32 s), 1 slow (U5B5, 10.88 s: window-stack-bridge blocked 10 s in a synchronous BAMF call, "NoReply") | arm-b.txt, journals/*U5B* |
| kill -SEGV to compiz, session at least 60 s old | 7 unlocked + 3 locked | 10/10 `code=dumped, status=11/SEGV` and restarted, NRestarts 1→10; 0 "already has a window manager" lines; 0 unity7 status=1 lines. Locked runs: LockedHint=yes before and after the crash. In run 8 the VT switch had not finished at the kill; runs 9 and 10 were on VT 8. The console unlock worked each time: LockedHint=no, VT 7, unity7 active. | segv.txt, segv-locked.txt |
| X loss (lightdm restart) under compiz at least 60 s old | 5 | 5/5 `code=exited, status=1/FAILURE`, 0 unity7 restarts, 0 dumped. The window starts at t0-2 s, so every exit line is recorded. The new session's unity7 started 18.4-36.0 s after the restart. One stop-sigterm timeout, in run 3; see below. | xloss.txt, journals/xloss2-* |
| stop under load (Logout at compiz age 10 s) | 6 | 5 stops measured, 0.078-0.240 s from "Stopped target unity-session.target" to "Stopped unity7.service", with every unity7 end line recorded. 0 stop-sigterm timeouts. Run 2 was not a stop of unity7; see below. | stopload.txt, journals/stopload2-* |
| property check | 1 | RestartPreventExitStatus=1, TimeoutStopUSec=15s, Restart=on-failure, DropInPaths from /usr/lib (no /etc) | property.txt |

## Residuals (observed; not passes)

1. **Other units restart after X loss and stall in synchronous D-Bus calls.** Follow-up UNITY-20261214-001.
   - CB: U5CB8, unity-panel-service, 25.6 s; U5CB2, window-stack-bridge, 10.1 s.
   - Arm B: U5B5, window-stack-bridge, 10.9 s. No unit was restarted there; window-stack-bridge waited on BAMF.
   - X loss runs 2-5:
     - 26-31 restarts of panel, u-s-d, bamf and autostart units;
     - systemd's "Transaction for graphical-session.target/stop is destructive" while a start job of
       xdg-desktop-portal was pending;
     - the old session's units began stopping 3.5-15.8 s after the X loss.
   - X loss run 3: `app-unity-indicator-appearance@autostart.service` reached its 5 s stop-sigterm timeout and was
     killed. It is restarted after a failure by unity-session's own `50-unity-restart.conf` (+unity3), and it exits 1
     when the display is gone.
   - On the prototype boot, X loss gave the next unity7 in 7.6-10.2 s. This boot was 40 min old with more than 30
     sessions in one user manager, and it took 18.4-36.0 s. Run 1 had no restart loop and still took 18.4 s: about 4 s
     to the new session, 6 s for the pre target, and 7 s in unity7's ExecStartPre (compiz-profile-selector). The VM
     was slower in this boot.
   - None of this changes the unity7 result: no restart, and no 90 s stop.
   - **Scope of UNITY-20261214-001 (C, 2026-12-14).** The four autostart units that unity-session's
     `50-unity-restart.conf` restarts on failure are also restarted on display loss. In X loss run 3 this gave the 5 s
     stop timeout of indicator-appearance. Exit 1 is a much broader signal for these user-facing apps than for compiz,
     so changing them needs its own enumeration and DC round. It is not part of +unity5.
2. **A second ibus-daemon was left in a logged-out scope** (U5CB9). Follow-up UNITY-20261214-002.
3. **A Logout(1) during session startup was refused** (stop run 2). cinnamon-session logged "Client ... failed to
   reply before timeout", then "Session not in running phase", and did not log out. The next run's lightdm restart
   ended the session. unity7 then exited 1 and was not restarted. The drop-in does not touch this path.

## Not covered

- The known limit stays: a crash whose restart loses the race for the window manager selection exits 1 and is not
  restarted until the next login. It was not seen in 20 crashes: 10 on the prototype and 10 here.
