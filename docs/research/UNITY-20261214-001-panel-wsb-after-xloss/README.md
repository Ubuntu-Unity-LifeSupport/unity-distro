# UNITY-20261214-001: session units restart and stall after X loss

status: investigating, re-measured on the current published stack (B, 2026-12-15)

**Report.** From UNITY-20261212-020 (pkg/cb-summary.md), on unity-session +unity5:
- after X loss, unity-panel-service and window-stack-bridge auto-restart and stall in synchronous D-Bus calls to bamf,
  for up to 25 s;
- in the CB pattern, logout took 10-29 s in 2 of 10 boots;
- an autostart unit hit a 5 s stop timeout (indicator-appearance, through unity-session's 50-unity-restart.conf);
- the lockscreen panel (unity-panel-service-lockscreen) keeps the default 90 s stop timeout.

**Boundary set by C.** Before changing unity's lockscreen/, tools/unity-lock-guard*, data/unity7.service.in or the
lock-guard units, ask C, because A has private work there.

## Machine

target2 from Clean-2, with the restore confirmed in the guest. The live stack was installed with setup.sh
(logs/00-setup.txt): unity +unity21, unity-session +unity6, unity-settings-daemon +unity19, ibus
1.5.34~rc2-1ubuntu0.1.

## 1. CB pattern on the current stack (logs/cb, logs/cb-analysis.txt)

The scripts are UNITY-20261212-020's, renamed: cold-first.sh, cycle-a.sh, logout.sh, capture.sh, result.sh and
cb-analyse.sh. Each run:
- starts cold;
- runs `systemctl restart lightdm` as soon as the boot session's compiz exists (X loss under a fresh session);
- sends a measured Logout(1) of the next session once that session is 60 s old.

| boot | result.sh | user jobs empty after Logout | auto-restarts in the boot, X loss and logout together (bamfdaemon / unity-panel-service); see the note below the table | stop-sigterm timeouts |
|---|---|---|---|---|
| L6CB1 | closed | 2.31 s | 4 / 2 | 0 |
| L6CB2 | closed | 4.55 s | 4 / 0 | 0 |
| L6CB3 | closed | 1.99 s | 4 / 2 | 0 |
| L6CB4 | closed | 5.62 s | 7 / 7 | **1: unity-panel-service, SIGKILL at its 15 s cap at the X loss** |
| L6CB5 | **slow** | **10.53 s**: window-stack-bridge took 10.21 s to stop | 5 / 2 | 0 |
| L6CB6 | closed | 1.65 s | 0 / 0 | 0 |
| L6CB7 | closed | 2.05 s | 0 / 0 | 0 |
| L6CB8 | closed | 1.64 s | 2 / 2 | **1: unity-panel-service, SIGKILL at its 15 s cap at the X loss** |
| L6CB9 | closed | 2.47 s | 3 / 2 | 0 |
| L6CB10 | closed | 1.90 s | 3 / 2 | 0 |

**Note on the restart column (DC round 1).** The counts cover the whole boot. In L6CB2 all 4 bamf restarts came
*after* the measured Logout. In L6CB4, 5 of the 7 panel restarts did: at 165.94 s the stop of graphical-session.target
was refused as "destructive" (xdg-desktop-portal had a start job queued), and the units then died from X loss and were
restarted. So the restart loops also happen at a normal logout, not only at the CB pattern's X loss.

On +unity5 this was 7 closed, 2 slow (10.2 s and 29.1 s) and 1 held by the ibus leftover. Now it is 9 closed and 1
slow. Two things are unchanged:
- In 2 boots the panel blocks at the X loss and is killed at the 15 s cap from UNITY-20261212-020, so its stop no longer
  reaches 25 s.
- window-stack-bridge stalls in the next session.

**What happens at the X loss** (all 10 boots, within 40 s of unity7's exit):
- Every X client of the session exits with **status 1**. That covers unity7, bamfdaemon, unity-panel-service,
  unity-settings-daemon, indicator-keyboard, and the autostart apps (indicator-appearance, nemo, onboard, a11y
  indicator, nm-applet, notify-osd, polkit agent, …).
- The units with `Restart=on-failure` are started again at once, against the display that is gone: "cannot open
  display: :0" and "Authorization required". They fail again until systemd's start limit stops them or the session's
  stop catches them:
  - bamfdaemon (bamfdaemon package);
  - unity-panel-service (unity-services);
  - unity-settings-daemon;
  - indicator-keyboard;
  - the 4 autostart units that carry unity-session's 50-unity-restart.conf (`Restart=on-failure`, `RestartSec=1s`).
- **window-stack-bridge** (hud package) never exits with status 1 in these journals; it is a victim, not part of the
  loop. It and the panel make synchronous D-Bus calls to `org.ayatana.bamf` while bamf is
  being restarted or activated. They get "NoReply" after 25 s.
  - In L6CB5 the next session's window-stack-bridge, started 86.8 s after boot, was still waiting for bamf at 137 s and
    at 162 s.
  - At the logout its stop waited for that call, 10.2 s.
- unity7 itself is not restarted: UNITY-20261212-020 gave it `RestartPreventExitStatus=1`.

**Next.**
- Trace the bamf → wsb/panel chain in the next session: why bamf is unavailable there (start limit, a stale
  activation, or a restart racing the new X).
- Reproduce the lockscreen panel's 90 s stop.
- Then options for the DC: `RestartPreventExitStatus=1` for the session's X clients, as unity7 has; a display check
  before restart; or graphical-session lifecycle changes. The units come from several packages: ours (unity-session,
  unity), and bamf, hud and indicator-keyboard.

## 2. Root cause (logs/cb, journals of L6CB4 and L6CB5)

**The restarts reach the next X server under the old session.** At the X loss, lightdm starts the next X server on
the same `:0` within about a second.
- The first restarts fail ("cannot open display", "Authorization required").
- A later restart can succeed against the *new* X server, still as a unit of the old, ending session.
- Example, L6CB4: unity-panel-service exited 1 at 79.9 s, was restarted twice, and the instance started at 80.7 s
  connected.
  - At 82.1 s the old session's graphical-session.target was stopped.
  - That instance was busy in D-Bus calls against the old session's names: "The name :1.81 was not provided",
    "Could not activate service 'indicator-keyboard'".
  - It ignored SIGTERM and was SIGKILLed at 97.3 s, the 15 s cap.
  - L6CB8 is the same.

**bamfdaemon's restart storm uses up its start limit, and the next session starts without BAMF.** L6CB5:
- bamfdaemon exited 1 at 81.65 s and was restarted 5 times in about 1 s, the last one at 82.74 s. That last restart
  *succeeded* ("Started" at 83.15 s) against the next X server, the same attach as the panel's.
- The session's stop stopped it at 84.0 s.
- When the next session's graphical-session.target came up (86.63 s), systemd refused the start:
  `bamfdaemon.service: Start request repeated too quickly … start-limit-hit` (86.77 s, and again at 86.93 s for
  window-stack-bridge's D-Bus activation request).
- The start limit itself clears at about 91.8 s. But window-stack-bridge's activation request from 86.93 s is left
  pending in dbus-daemon: systemd does not report a job that failed on the start limit (dbus#458, systemd#28877), and
  the session bus `service_start_timeout` is 120 s. So every later D-Bus activation of `org.ayatana.bamf` in that
  session timed out at the callers' 25 s instead of failing:
  - unity-panel-service: "Unable to get org.ayatana.bamf matcher … timeout" at 115.4 s;
  - compiz/Unity: the same at 119.1 s;
  - window-stack-bridge: NoReply at 137.0 s and 162.0 s.
- bamfdaemon was not started again in that session. The whole measured session (78-151 s) ran **without BAMF**, so
  Unity had no window-to-application matching.
- At its logout window-stack-bridge's stop waited 10.2 s, for the second NoReply.
- In the other 9 boots bamf started again in the next session (logs/cb-analysis.txt, journals).

**The lockscreen panel's 90 s stop** has not been observed.
- unity-panel-service-lockscreen.service has `Restart=on-failure` and no stop-timeout drop-in, so it keeps the default
  90 s.
- It runs only while Unity's own lockscreen is up (unity-screen-locked.target). On this stack, locking goes through
  light-locker (UNITY-20261214-002 logs/14), and the unit appears in none of the 10 CB journals.
- So this part is a property of the unit, not a measured stall. The unit is next to A's lockscreen work, so any change
  to it goes through C first.

**Root cause.**
- Units whose program exits 1 because its X display is gone are treated by `Restart=on-failure` like a crashed
  service.
- systemd restarts them within the dying session. The restarts either fail into a start limit (bamfdaemon, which then
  blocks D-Bus activation in the next session) or attach to the next X server as members of the old session, and then
  stall in its stop (unity-panel-service).
- UNITY-20261212-020 fixed exactly this for unity7 with `RestartPreventExitStatus=1`. The other session units still
  have it.
- **The second line.** At session start, run-systemd-session resets only units in state `failed`. bamf was
  *inactive* after its stop in L6CB5, so its start-limit counter carried into the next session.
- **The existing reset loop in fact resets nothing** (DC round 2, checked on builder, systemd 259).
  - `systemctl --user --no-legend --state=failed list-units` prints a `●` column in front of each failed unit.
  - So the loop's `cut -f1 -d' '` yields `●`, the `show -p PartOf` call on it fails, and the unit is skipped.
  - No failed graphical-session unit has ever been reset at session start.

## 3. Fix: unity-session 49.4+unity7 (branch b/UNITY-20261214-001, 73f158e; build-unity7)

**Code** (DC rounds 1-3 APPROVE):
- **a4d19bc** adds `session-no-restart-on-x-loss.conf` (`RestartPreventExitStatus=1`), installed as
  `50-unity-session-no-restart-on-x-loss.conf` for bamfdaemon, unity-panel-service, unity-settings-daemon and
  indicator-keyboard. It also adds `RestartPreventExitStatus=1` to the autostart drop-in 50-unity-restart.conf.
- **0d4b462:** run-systemd-session resets every inactive or failed `PartOf=graphical-session.target` unit, using
  `--plain`, awk on the first column, quoted names and `|| true`.
- **73f158e:** changelog +unity7.

**Machine.** target2 from Clean-2 (restore confirmed in the guest), with the live stack from setup.sh and then the built
deb (d35704e7…) through dpkg -i (logs/10).

**Test 6, property check (logs/10).** The 4 covered units, unity7 and the 4 autostart units, all loaded from the user
manager, show `RestartPreventExitStatus=1`. Restart is still on-failure. The stop timeouts are unchanged.

**Test 1, CB pattern ×10 (logs/fixcb, logs/fixcb-analysis.txt).**

| | before (L6CB, logs/cb) | with the fix (F7CB) |
|---|---|---|
| result.sh | 9 closed, 1 slow (10.5 s) | **10 closed**, 1.59-3.32 s |
| auto-restarts of any unit after an exit | in 9 of 10 boots (bamf up to 7, panel up to 7, indicator-keyboard, autostart units) | **0 in all 10** |
| start-limit-hit | bamf in L6CB5 | **0** |
| bamf in the next session | absent for the whole session in L6CB5 | **started 1.4-5.0 s after the next graphical-session.target in all 10** |
| "Unable to get org.ayatana.bamf matcher" / window-stack-bridge NoReply | L6CB5 | **0**. The remaining NoReply lines are pulseaudio's bluez query, cinnamon-session's idle-monitor calls (present before as well) and one compiz active-window query. |
| longest unit stop at the measured logout | window-stack-bridge 10.21 s (L6CB5) | **1.73 s** (unity-panel-service) |
| stop-sigterm timeouts | panel SIGKILLed at 15 s at the X loss in 2 boots | 2, in units the fix does not cover; see below |

**Two stop timeouts with the fix, at the X loss, in units the fix does not cover:**
- **F7CB1:** unity7. The lightdm restart (89.25 s) came while the boot session's compiz was still loading its plugins
  (unityshell at 89.24 s). compiz did not end on SIGTERM and was killed at unity7's 15 s cap from UNITY-20261212-020.
  This is the CB pattern's edge: X loss 6 s into compiz's start.
- **F7CB7:** zeitgeist.service (zeitgeist-daemon, `Type=dbus`, not an X client).
  - The old session's stop began on time at the X loss (81.3 s). zeitgeist-daemon did not react to SIGTERM and was
    SIGKILLed at its default 90 s (171.5 s), so the next desktop came about 117 s after the X loss.
  - Not seen in the 10 boots before the fix, nor in UNITY-20261212-020's or -002's journals.
  - **Frequency: 1 in 20 boots with the fix, 0 in 10 without.** F7CB11-20 below: 0 restarts, 0 start-limit-hit, 0
    stop timeouts, and bamf 1.2-2.5 s after the next graphical-session.target.
  - zeitgeist is not covered by the fix, and its stop begins at the same moment of the X loss as before. So this is
    recorded as an unattributed residual: zeitgeist-daemon can ignore SIGTERM at an X loss. It is proposed to C as a
    backlog item (a stop cap for zeitgeist.service).
  - **Can the change reach it? (C's check; logs/16-zeitgeist-at-xloss.txt, all 30 CB journals.)**
    - **Is it touched?** zeitgeist.service is `PartOf=graphical-session.target`, so the new reset loop (0d4b462) does
      call `reset-failed` on it if it is inactive at session start. None of the new drop-ins covers it.
    - **When the reset runs.** It runs in run-systemd-session *before* graphical-session.target is reached:
      - F7CB7: the target was reached at 66.66 s; zeitgeist was first D-Bus-activated at 68.67 s, by
        zeitgeist-datahub, and started at 71.30 s.
      - At the reset the unit had never been started in that user manager (a fresh boot), with zero restart and
        start-limit counters. `reset-failed` on it changes nothing, and it does not touch processes.
    - **Its state before the X loss** is the same in all 30 boots, with and without the fix:
      - freshly activated in the boot session, never restarted;
      - 5.4-26.3 s old at the X loss (F7CB7: 10.0 s);
      - its stop otherwise takes 0.01-0.87 s.
    - **Where it was stuck.** Not visible. zeitgeist-daemon logged nothing between its start and the SIGKILL, and a
      SIGKILL leaves no core.
    - **Conclusion.** The change cannot plausibly reach this hang: the only touch is a no-op reset of a unit that had
      not started yet. So 1 in 20 against 0 in 10 is treated as chance. Registered by C as UNITY-20261215-011.

**Test 1, second series F7CB11-20 (logs/fixcb).** 10 of 10 closed (1.70-3.42 s), with 0 restarts, 0 start-limit-hit and
0 stop-sigterm timeouts. bamf started 1.2-2.5 s after the next graphical-session.target. In total, 20 of 20 boots
closed.

**Test 4, a crash still restarts (logs/11).** In a normal session, an ordinary `kill -SEGV` of the main process
restarted each daemon (NRestarts 0 → 1, new MainPID): bamfdaemon, unity-panel-service, unity-settings-daemon and
indicator-keyboard.
- The xdg-autostart units are generated with `ExitType=cgroup`. A SEGV of the main process alone was survived by a copy
  the program started itself (unity-indicator-appearance, nemo-desktop), so systemd had nothing to restart; our
  drop-in plays no part in that.
- With SEGV sent to every process of the unit (`systemctl --user kill -s SEGV --kill-whom=all`), systemd restarted
  both units (NRestarts 0 → 1).
- **onboard and a11y-profile-manager-indicator** (Python): the commands as run are in fix/segv2-as-run.txt, and
  fix/segv2.sh is a cleaned-up reconstruction. The raw journal is logs/11b-autostart-crash-journal.txt.
  - **onboard.** The main-PID SEGV (step 1, about 296 s) killed the main process: "Main process exited, status=11/SEGV"
    at 299.78 s. The unit stayed active until its other processes ended (ExitType=cgroup), then failed at 318.73 s
    and was restarted at 319.86 s ("restart counter is at 1"). Both 8 s checks in the log came before that.
  - **a11y.** The SEGV to all processes (step 2) gave "status=11/SEGV" at 321.35 s and a restart at 337.61 s.
  - **Then SIGABRT to all processes:** code=dumped and a second restart for each (onboard 342.86 s, a11y 349.86 s;
    NRestarts 1 → 2).
  - So all four autostart units restart after a crash signal.
- bamfdaemon's restart was "immediately on client request": a D-Bus activation cut short its 1 s RestartSec. It is
  still a restart under its Restart= setting.

**Tests 2 and 3, normal logout and quick re-login ×10 (logs/12).** cycle-a.sh: Logout(1), then the next session
within 3 s.
- result.sh: 10 of 10 closed, 0.35-2.44 s.
- 0 auto-restarts during the cycles. The 6 restarts in that boot's journal are the 6 SEGV restarts of test 4.
- 0 start-limit-hit and 0 stop timeouts. bamf started 1.7-6.6 s after each new graphical-session.target.

**Test 5, X loss under a session at least 60 s old ×5 (logs/13).**
- 0 auto-restarts, 0 start-limit-hit, 0 stop timeouts. The longest unit stop was 1.70 s (unity-panel-service), and
  bamf came up 1.7-2.2 s after each of the 5 X losses (1.7-2.6 s over all 12 sessions in the window).
- The first summary block in that log is invalid: in the guest's ru locale awk read the times as integers. The
  numbers above are the recomputation with `LC_ALL=C`. The raw user journal of that window is logs/13-fix-xloss-journal.txt: 0
  "Scheduled restart", 0 start-limit-hit, 0 stop timeouts, 12 graphical-session.target starts.

**Tests 7 and 8, the reset at session start (logs/14).**
- **A failed dummy is reset.** The dummy `PartOf=graphical-session.target` unit t001-failed was failed (exit-code,
  NRestarts=4) before the next session. After it started it was inactive with NRestarts 0, and it started; the old loop
  never reset a unit.
  - t001-inactive was already inactive with NRestarts 0 before the session, so it shows nothing.
  - In the earlier invalid run (logs/14-…-invalid-setup), two failed dummies (core-dump, NRestarts 1 and 3) were reset
    the same way.
- **The start-limit counter itself:** a start-limit refusal could not be built by hand on systemd 259. Manual starts
  after a crash storm still ran (control units, logs/14 and the two `-invalid-` logs). The counter reset rests on
  systemctl(1): reset-failed "also resets … the start rate limit counter".
- **Test 8:** a not-found unit was kept in memory (t001-missing), and the session started normally.

**Outside a Unity session (C's question; logs/15).** Clean-2 has `/usr/share/xsessions/cinnamon.desktop` but not
cinnamon-session-cinnamon, and lightdm fell back to the default session. No other session type can be installed
without adding packages, so this is reasoning only:
- the drop-ins act only on an exit with status 1;
- for these four programs and the autostart units, status 1 means a failed display or `gtk_init` (DC round 1 audit);
- in any session they are no longer restarted against a display that is gone, and are still restarted after a crash.
