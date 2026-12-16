# UNITY-20261214-001: design options

Revised after DC round 1 (dc-round1.md: REVISE). The changes are marked "(DC 1)".

## The problem

At X loss every X client of the session exits with status 1. Units with `Restart=on-failure` are restarted inside the
dying session (README section 2). Two harms follow:
- **bamfdaemon** restarts 5 times in about 1 s and hits its start limit. In the next session D-Bus activation of
  `org.ayatana.bamf` then times out after 25 s (window-stack-bridge, unity-panel-service, compiz). bamf can stay down
  for the whole session (L6CB5), and window-stack-bridge's stall carries into that session's logout (10.2 s).
- **unity-panel-service** restarts can attach to the next X server as members of the old session. They stall in their
  stop until the 15 s cap kills them (L6CB4, L6CB8), which delays the next desktop.

The units and where they come from:

| unit | package (ours?) | Restart | stop timeout |
|---|---|---|---|
| bamfdaemon.service | bamfdaemon (no) | on-failure | default 90 s |
| unity-panel-service.service | unity-services (ours, unity); drop-in from unity-session (ours) | on-failure | 15 s (drop-in) |
| unity-panel-service-lockscreen.service | unity-services (ours) | on-failure | default 90 s |
| unity-settings-daemon.service | unity-settings-daemon (ours) | on-failure | default |
| indicator-keyboard.service | indicator-keyboard (ours, packages/indicator-keyboard +unity3) (DC 1) | on-failure | default |
| window-stack-bridge.service | hud (no); never exits 1 in the journals, only waits for bamf (DC 1) | on-failure | default |
| hud.service | hud (no) | none (Type=dbus) | default |
| 4 xdg-autostart units | drop-in 50-unity-restart.conf from unity-session (ours) | on-failure, 1 s | default |

## Existing fixes and precedents (subagent search 2026-12-15)

- **No fix upstream.** bamf's unit is unchanged since 2016 (`PartOf=graphical-session.target`, `Type=dbus`,
  `Restart=on-failure`). Open, unfixed reports:
  - LP #2022158: bamf "Service fails after a logoff and a log-back-in";
  - LP #1749224: Plank on Cinnamon, "bamfdaemon.service: Start request repeated too quickly" after a quick re-login.
  - Nothing was found for unity, hud or indicator-keyboard.
- **Why the next session waits 25 s instead of failing.** systemd reports a failed D-Bus activation only when queuing
  the job fails, not when the job hits the start limit. dbus-daemon does not watch the job result, so callers wait
  for their own method timeout. Open bugs: dbus#458 and systemd#28877. dbus-broker reports the failure at once.
- **GNOME** does not restart the tree at session end.
  - gnome-session-monitor starts `gnome-session-shutdown.target` irreversibly when the session leader goes away.
  - That target `Conflicts=graphical-session.target`, which cancels pending restarts.
  - Its service units also carry `CollectMode=inactive-or-failed`, so a failed unit is unloaded and its start-limit
    counter does not carry into the next session.
  - gnome-shell's X11 unit uses `SuccessExitStatus=1` with a start limit.
- **KDE** only tightens the start limit for plasmashell.
- **`RestartPreventExitStatus=`** appears in none of these. It is our own unity7 choice from UNITY-20261212-020.

## Options

**R1: `RestartPreventExitStatus=1` for the session's X clients, in drop-ins shipped by unity-session (chosen).**
- This is what UNITY-20261212-020 did for unity7. Status 1, which is how these programs end when their display goes,
  no longer restarts. A crash by signal (SEGV, ABRT) still restarts.
- **Covered units** (DC 1; window-stack-bridge dropped, because it does not exit 1 and could not be audited):
  - bamfdaemon, unity-panel-service, unity-settings-daemon, indicator-keyboard: new files
    `50-unity-session-restart.conf` in their `.service.d` directories;
  - the autostart units: one more line in the existing 50-unity-restart.conf.
- **Per-unit status-1 audit** (DC 1, sources):
  - bamfdaemon, unity-panel-service, unity-settings-daemon and indicator-keyboard exit 1 only on an X or `gtk_init`
    failure, or on an option error. Losing the bus name exits 0 or SIGTERM.
  - The panel's `ExecStartPre` check exits 1, but that is not the main process status.
  - **Accepted risk:** an autostart program that exits 1 for another reason, such as a Python traceback in onboard, is
    no longer restarted.
- **Scope (DC 1, corrected).** Drop-ins in `/usr/lib/systemd/user/<unit>.d/` apply to every session the user manager
  runs, not only Unity sessions. With unity-session installed, a crash-free exit 1 of these programs is not restarted in
  any session. Since these programs exit 1 only when their display or initialisation fails, the effect outside Unity is
  the same: no restarts against a dead display. The changelog will say so.
- **Layer.** unity-session: one package, one publication, as with the unity7 and panel drop-ins it already ships.

**R1b, the second line (DC 1, revised after DC 2): at session start run-systemd-session resets every *inactive or
failed* unit that is `PartOf=graphical-session.target`.**
- `systemctl --user reset-failed` also resets a unit's start-limit counter, whatever the unit's state.
- **Why the old loop does nothing.** It covers only `--state=failed`, and as written it resets nothing at all (README
  section 2: the `●` column). bamf was *inactive* after its stop in L6CB5, so its counter carried into the next session.
- **New loop.**
  - The names come from `systemctl --user list-units --all --plain --no-legend --state=inactive,failed`. That lists the
    units in memory, including not-found and masked ones (DC 3). The safety comes from `|| true`.
  - The unit is the first column (awk).
  - The reset call carries `|| true`, so that under `set -e` one odd unit cannot abort the session start.
- **Active units are left alone**, so their NRestarts and restart back-off stay intact.
- **Remaining race.** A D-Bus activation that arrives before the reset can still hit the start limit and leave a
  120 s pending activation. Examples are one from the old session's end, or one from an early client such as ibus.
  R1b does not fix this. R1 removes the storm that causes it.
**R2: A display check before each restart (`ExecCondition=` running an X probe).**
- Rejected. The new X server on the same `:0` is up within about 1 s, and a probe would succeed against it. That is
  exactly the L6CB4 case.

**R3: Fix the consumers: asynchronous bamf calls in window-stack-bridge and unity-panel-service, and a shorter
activation timeout.**
- It removes the 25 s stalls but not the storms. It is code in two packages (hud, unity), with upstream behaviour.
  Complementary at best.

**R4: Reset the start limit (`StartLimitIntervalSec=0`) for bamfdaemon.**
- It hides one symptom. The storm still attaches restarts to the next X server.

**R5: `CollectMode=inactive-or-failed` on bamfdaemon and the other session units (GNOME's pattern).** Replaced by R1b (DC 1).
- A unit that failed in the old session is unloaded, so its start-limit counter does not block the next session's
  activation.
- It does not stop the storm. Restarts can still attach to the next X server (the L6CB4 panel case).
- It fits with R1 as a second line of defence for bamf.

**R6: End the old session's units at once when the session leader goes, as gnome-session-monitor does.**
- unity-session (run-systemd-session) would stop graphical-session.target, or start a conflicting shutdown target,
  as soon as X or the session manager is lost. Pending restarts are then cancelled.
- This is the structural fix and covers units we cannot list in advance.
- It changes session-end handling in our own package, and it has to win the race against `RestartSec`, which is only
  0.1-1 s. Larger than R1. **Deferred to a separate task (DC 1)**, together with the refused stop of
  graphical-session.target at logout seen in L6CB4.

## Lockscreen panel

Left out of this change (DC 1).
- The unit is `PartOf=unity-screen-locked.target`, was not observed on this stack, and lies inside C's boundary.
- A written proposal went to C: `TimeoutStopSec=15s` and `RestartPreventExitStatus=1` as a drop-in.

## Tests a fix must pass (DC 1)

1. **CB pattern ×10**, with restarts counted separately for the X-loss window and the logout window:
   - 0 auto-restarts of the covered units;
   - 0 start-limit-hit;
   - `org.ayatana.bamf` owned (NameHasOwner) within 10 s of the next session's graphical-session.target;
   - no stop-sigterm timeout, and no unit stop above 5 s.
2. **Normal logout ×10:** 0 auto-restarts during the logout (the L6CB4 case).
3. **Quick re-login ×5** (LP #1749224): bamf up every time.
4. **SEGV** of bamfdaemon, unity-panel-service, unity-settings-daemon, indicator-keyboard and one autostart unit: each
   restarts (NRestarts +1).
5. **X loss** under a session at least 60 s old, ×5.
6. **Property check:** `show -p RestartPreventExitStatus` on every covered unit, including the escaped autostart names.
7. **reset-failed:**
   - a dummy `PartOf=graphical-session.target` unit pushed over its start limit and left *inactive*, and another one
     *failed*;
   - after a session start, both start (DC 2).
8. **Parsing:** with a failed and an unloaded `PartOf=graphical-session.target` unit present, the session still starts
   (DC 2).
