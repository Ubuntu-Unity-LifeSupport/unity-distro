# UNITY-20261201-010 / UNITY-20261202-003: lockscreen stays in place while the shell restarts

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity20 (on the published +unity19).

## Symptom

If the desktop shell (compiz with Unity) stopped or crashed while the screen was locked, the session could become
usable for a moment before the restarted shell locked it again. Separately, a lock request that could not take the
keyboard and pointer at once could leave the session unlocked.

## Change

- While the session is locked, the X server keeps Unity's lockscreen windows if compiz ends, and keyboard focus stays on
  the lockscreen.
- A small helper, `unity-lock-guard` (user units `unity-lock-guard@.service` and `unity-lock-guard-fallback@.service`),
  runs while the session is locked. If the compositor goes away, it covers the screen and holds keyboard and pointer
  until the restarted Unity has locked again, then hands over and exits. If Unity does not come back in time, the display
  manager's lock takes over. It does nothing when another screen locker owns the session.
- While the session is locked, Unity moves more kinds of windows that open over the lockscreen back below it.
- When the lockscreen cannot take the keyboard and pointer at once and the session is (or may be) locked, it keeps
  retrying instead of giving up.
- New runtime dependencies libx11-xcb1, libxcb1 and libxres1 (installed on a standard desktop); new Build-Depends
  libx11-xcb-dev and libxres-dev.

## Tests

- A matrix of crash and lock scenarios on target, each on a cold boot with the build installed before the boot, and the
  everyday regression suite (lock and unlock paths, panel indicators while locked, menus and popups after unlock,
  suspend and resume while locked, switching user, CPU use while idle and locked, the unit tests, screen edges after
  unlock) against the published +unity19.
- The build was reviewed by a design reviewer before each change and by an independent verifier; see
  [verifier.md](verifier.md).
- Publication build: rebuilt from a source tree identical to the tested one; all binaries are byte-identical to the
  tested build ([gate/](gate/)).

Behaviour that is the same on the published +unity19 was filed separately (UNITY-20261214-003 to -007 and -009).

## Upstream

None.
