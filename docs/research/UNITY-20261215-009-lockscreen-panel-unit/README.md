# UNITY-20261215-009: unity-panel-service-lockscreen.service on X loss and at session end

status: no change (Design Challenger: REJECT, 2026-12-18); this card is the record

**Report** (from UNITY-20261214-001): `unity-panel-service-lockscreen.service` has `Restart=on-failure` and the default
90 s stop timeout. The desktop panel `unity-panel-service.service` got two drop-ins from unity-session +unity7
(`RestartPreventExitStatus=1`, `TimeoutStopSec=15s`); the lockscreen variant did not. Proposal: the same two settings
for the lockscreen variant.

## The unit (unity-services 7.7.1+26.04.20260306-0ubuntu3+unity22)

- `PartOf=unity-screen-locked.target`, `Restart=on-failure`, no drop-ins, default stop timeout 90 s.
- `unity-screen-locked.target` has `Requires=unity7.service`, `Wants=` this unit and `PartOf=graphical-session.target`.
- Unity's own lock screen starts the target on every lock and stops it at unlock (`lockscreen/LockScreenController.cpp`,
  `SYSTEMD_LOCK_TARGET`). Nothing else starts the unit: its bus name `com.canonical.Unity.Panel.Service.LockScreen`
  has no D-Bus activation file.
- So the unit runs only while Unity itself is the locker. With light-locker as the locker (the default) it never runs.

## What exit status 1 means for this program (services/panel-main.c)

- Status 1: the command line does not parse (`return 1`), or GTK cannot open or loses its X display (`gtk_init` and
  GDK's X I/O error handling end the process with status 1).
- Status 0: SIGTERM or SIGINT, or the bus name is lost (each ends the GTK main loop).
- A crash ends with a signal.

## Measurements (published stack, target, Unity as the locker with light-locker ended)

Cold boots d4639c84 and 96832d2e. Records: the unit's and the target's journal of both boots.

| case | what the unit did |
|---|---|
| lock, then unlock | started with the target; stopped at unlock |
| SIGSEGV of the lockscreen panel while locked | restarted at once (restart counter 1), bus name back |
| SIGSEGV of compiz while locked | the target stopped with unity7 (`Requires=`), the unit stopped in 1.65 s; the restarted Unity locked again and the unit started; the panel is on the lock screen (screenshot) |
| X server gone while locked (`systemctl restart lightdm`) | exit status 1, one restart scheduled and started in the ending session, then stopped with the target 0.2 s later; the next session started normally |
| session ended while locked (`loginctl terminate-session`) | exit status 1, restarted 5 times within 0.7 s, each exiting 1, then the start limit: unit `failed` |
| next session, lock | the failed unit started normally with the target; panel present |

- No stop of this unit took longer than 2 s; the 90 s stop timeout was not reached in any case.
- The restarts after status 1 do nothing useful: the display they need is gone.

## Weighing the proposal

- `RestartPreventExitStatus=1` removes the futile restarts at X loss and session end (above: 1 and 5 restarts).
- A crash (signal) is still restarted, so the measured crash case is unchanged.
- Risk: the lock screen without its panel, if the program exits 1 while the display is still there. From the code,
  that is only a command line that does not parse (fixed in the unit, so a restart would fail the same way) or GTK
  failing to open a display that exists (for example a refused connection). In that case the unit stays failed until
  the next lock, which starts the target again. The lock itself, the password entry and the lock guard do not depend
  on this unit.
- `TimeoutStopSec=15s` only bounds a stop that never happened in the measurements; the desktop panel already uses the
  same value.
- Not decided here: whether the settings belong in the unit file (unity) or in drop-ins from unity-session next to the
  desktop panel's, and whether the start limit after session end matters for the next session.

## Existing fixes

None: upstream Unity's unit is unchanged; UNITY-20261214-001 covered the precedents (GNOME, KDE, bamf) for the session
units.

## Start limit after a session end

- The unit's start limit is 5 starts in 10 s; after a session ended while locked, the unit was left failed after the
  fifth start ("Start request repeated too quickly").
- The failed state carries over in the same user manager: the session-start reset in unity-session resets only units
  that are `PartOf=graphical-session.target`, and this unit is `PartOf=unity-screen-locked.target`.
- The next session's lock started the unit normally. Only `Wants=` links the target to the unit, so a lock inside the
  10 s window would still start, only without its panel.

## Corrections from the Design Challenger

- At session end the restarts did not lose the display: the X server on :0 was still there and refused the connection
  ("Authorization required ... cannot open display: :0", logs/journal-boot-96832d2e.txt). So "exit 1 while a display
  exists" is the session-end case itself, not only a rare one.
- Bounds the table already shows: the unit runs only when Unity is the locker (light-locker is the default), and
  `Requires=unity7.service` on the target stops the panel together with the shell.
- The 15 s stop timeout of the desktop panel was for a panel blocked in a synchronous D-Bus call (application menus,
  bamf). The lockscreen mode does not load that part (`services/panel-service.c`), and unlock does not wait for the
  stop.

## Decision

No change. `RestartPreventExitStatus=1` would remove futile restarts nobody sees, and it would give up today's
recovery of the panel after a transient exit 1 during a lock: the panel client reconnects when the service's bus
name comes back, while Unity starts the target only once per lock. Without the restart the lock screen would stay
without its indicators, the keyboard layout among them, until the next lock. `TimeoutStopSec=15s` bounds a stop that
was never longer than 2 s and has no slow path in the lockscreen mode.

Reopen only if a stop over 15 s, or restarts at session end that a user can notice, are measured. A change would then
go into unity-session drop-ins next to the desktop panel's, not into unity's unit file.
