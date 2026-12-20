# UNITY-20261212-015: screen locking early in a session and with a dialog open

Package: unity-session 49.4+unity11 (on the published +unity10).

## Symptom

A screen lock requested in the first seconds of a session, or while
another program held the keyboard (for example Unity's log-out dialog),
was not always reliable.

## Change

- The screen locker (light-locker) of a Unity session starts from
  /etc/X11/Xsession.d/53unity-session_light-locker, at the start of the
  session instead of after the session manager, when the user's
  autostart settings start it at all. The session manager's own start
  of it finds it running and exits. Other desktops are not touched.
- unity-session-lock-fallback keeps a lock request for a Unity session
  until the screen locker has locked it, the session is unlocked or the
  session ends, and asks the screen locker again in the meantime, at
  growing intervals, for up to five minutes. It accepts signals only
  from logind. No new privileges; the service unit is unchanged.

It never locks a session nobody asked to lock, or a guest or
password-less account. A user whose lock-screen setting is off is not
locked; in the first two seconds after a lock request the setting may
not have been read yet.

## Tests

On target with password login and a cold boot with autologin;
light-locker as the screen locker, and Unity as the screen locker for
an ordinary lock request; with Unity's log-out dialog open; suspend;
user switching; a restart of the service; Ctrl+Alt+L; a user with the
lock screen turned off; the upgrade from +unity10. Every lock was
checked with logind's LockedHint and the screen locker's state.

Measured: light-locker started within about a second of a password
login and at about +7 s on a cold boot with autologin; before, it
started after the session manager.

## Limits

- While Unity's log-out dialog is still open after an unlock,
  light-locker can answer other programs slowly for up to about 14 s.
  No lock is lost or added. A Unity change that closes the dialog on a
  lock request follows separately.
- A user with several LightDM sessions under the same name (several
  seats) gets the screen locker's lock only, not LightDM's.

## Publication

- Source: commit 526badd on Ubuntu-Unity-LifeSupport/unity-session
  branch a/UNITY-20261212-015-u11, on the published +unity10 06263f3.
- Build, target test and repository steps: build-gate/ and gate/.
