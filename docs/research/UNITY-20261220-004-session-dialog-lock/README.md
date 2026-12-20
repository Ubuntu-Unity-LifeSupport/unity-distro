# UNITY-20261220-004: close the end-session dialog on a lock request

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity24 (on the published +unity23).

## Change

When a screen lock is requested for the session through logind (for example
`loginctl lock-session`, or a locker that asks logind) while Unity's log-out,
restart or shut-down dialog is open, Unity now closes the dialog and cancels
its request, as the dialog's close button does. The screen locker in use,
light-locker or Unity's own lock screen, then takes the screen as usual.
Before, this happened only with Unity's own lock screen.

A dialog that is shown while the session is already locked or not active is
left as it is; it stays open after the unlock and works as before.

## Tests

Unit tests (tests/test_session_controller.cpp, built and run in a separate
chroot, see ut/): the dialog is cancelled and hidden on a lock request while
shown or fading in; nothing happens while it is hidden, closed, fading out,
after the controller is destroyed, or while the session is locked or not
active; two requests cancel once. 29 of 29 tests pass. Each condition of the
change was removed in turn (ut/mutations/, m1-m4) and every removal makes at
least one of the new tests fail (ut/results/summary.txt). The package build
itself runs without unit tests, as before.

On target after the upgrade and a reboot:
- dialog open on an unlocked session, then a lock request: the dialog is
  cancelled (also with a log-out inhibitor present, where it waits for the
  user) and light-locker locks the session; every lock was checked with
  logind's LockedHint and the locker's state;
- dialog requested while the session is locked, five times, once after a
  suspend: the dialog stays open after the unlock and works, nothing is
  cancelled, the session and Unity keep running;
- dialog open while the session is not active, then a lock request: after
  the unlock the dialog stays open and works.

## Publication

- Source: commits 4896ea33 (code and tests) and 401b99e4 (changelog) on
  Ubuntu-Unity-LifeSupport/unity branch a/UNITY-20261220-004-u24, on the
  published +unity23 a5c6572d.
- Build: build-gate/ (sbuild with the published nux +unity3 as extra
  packages, as for earlier unity builds).
