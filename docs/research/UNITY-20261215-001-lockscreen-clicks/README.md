# UNITY-20261215-001: mouse clicks stay on the lockscreen while locked

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity22 (on the published +unity21).

## Symptom

While the screen was locked, in rare cases a mouse click could reach a window behind the lockscreen, in the moments
when the desktop shell was restarting or briefly did not hold the pointer.

## Change

- While the session is locked, the lock guard (`unity-lock-guard`, added in +unity20) also holds a passive grab of the
  pointer buttons. A click that the lockscreen does not hold at that moment goes to the guard and is dropped, instead
  of reaching a window. The guard releases this grab as soon as it holds the screen itself, and when the session is
  unlocked.
- If another program already uses some mouse button combinations on the desktop, the guard leaves those to it and
  takes the others.
- The lockscreen takes the keyboard even when it cannot take the pointer at once, and keeps retrying the pointer.
- No new dependency.

## Tests

- Crash and lock scenarios on target, each on a cold boot with the build installed before the boot, compared with the
  published +unity21; and the everyday regression suite (lock and unlock paths, panel indicators and menus while
  locked, a second screen locker, accessibility mode, suspend and resume while locked, switching user, two monitors,
  CPU use while locked, the unit tests, screen edges after unlock) against the published +unity21.
- The change was reviewed by a design reviewer before implementation and on the patch, and by an independent
  verifier; see [verifier.md](verifier.md).
- Publication build: built from the tested source with only the changelog entry changed; see [gate/](gate/).

## Upstream

None.
