# UNITY-20261214-001: design options (draft for the DC)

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
| indicator-keyboard.service | indicator-keyboard (no) | on-failure | default |
| window-stack-bridge.service | hud (no) | on-failure | default |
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

**R1: `RestartPreventExitStatus=1` for the session's X clients, in drop-ins shipped by unity-session (recommended).**
- This is what UNITY-20261212-020 did for unity7: status 1, which is how GDK/Qt end when the display goes, no longer
  restarts. A crash by signal (SEGV, ABRT) still restarts.
- The drop-ins go next to the existing unity-session ones (unity-panel-service.service.d, 50-unity-restart.conf) for
  bamfdaemon, unity-panel-service, unity-settings-daemon, indicator-keyboard and window-stack-bridge, plus a
  `RestartPreventExitStatus=1` line in 50-unity-restart.conf. They change other packages' units only inside a Unity
  session, since they ship with unity-session.
- Expected effect:
  - no restart storm, so no start limit for bamf;
  - the next session's graphical-session.target starts the units fresh;
  - D-Bus activation of bamf works.
- **Risk to measure:** a unit that exits 1 for some other, transient reason inside a live session is no longer
  restarted. That needs a per-unit audit: what does status 1 mean for each program?
- **Is our package the right layer?** The units belong to other packages and are session-agnostic. The behaviour is
  specific to how the Unity session ends, and unity-session already carries the unity7 and panel drop-ins.

**R2: A display check before each restart (`ExecCondition=` running an X probe).**
- Rejected. The new X server on the same `:0` is up within about 1 s, and a probe would succeed against it. That is
  exactly the L6CB4 case.

**R3: Fix the consumers: asynchronous bamf calls in window-stack-bridge and unity-panel-service, and a shorter
activation timeout.**
- It removes the 25 s stalls but not the storms. It is code in two packages (hud, unity), with upstream behaviour.
  Complementary at best.

**R4: Reset the start limit (`StartLimitIntervalSec=0`) for bamfdaemon.**
- It hides one symptom. The storm still attaches restarts to the next X server.

**R5: `CollectMode=inactive-or-failed` on bamfdaemon and the other session units (GNOME's pattern).**
- A unit that failed in the old session is unloaded, so its start-limit counter does not block the next session's
  activation.
- It does not stop the storm. Restarts can still attach to the next X server (the L6CB4 panel case).
- It fits with R1 as a second line of defence for bamf.

**R6: End the old session's units at once when the session leader goes, as gnome-session-monitor does.**
- unity-session (run-systemd-session) would stop graphical-session.target, or start a conflicting shutdown target,
  as soon as X or the session manager is lost. Pending restarts are then cancelled.
- This is the structural fix and covers units we cannot list in advance.
- It changes session-end handling in our own package, and it has to win the race against `RestartSec`, which is only
  0.1-1 s. Larger than R1. To be weighed by the DC.

## Lockscreen panel

The unit has no stop cap, and the same `Restart=on-failure`. Not observed on this stack, where locking goes through
light-locker. Proposal: the same two drop-in lines (`TimeoutStopSec=15s`, `RestartPreventExitStatus=1`). It sits next to
A's lockscreen work, so C decides before anything is changed there.

## Tests a fix must pass

1. CB pattern, 10 cold boots, against today's L6CB (logs/cb): 0 restarts after the X loss for the covered units, 0
   start-limit hits, bamf up in every next session, and no stop above 5 s at logout.
2. A SEGV of each covered daemon in a live session still restarts it.
3. Normal logouts stay clean, and so does an X loss from a session that has been running for a while.
4. Per-unit status-1 audit, with sources.
