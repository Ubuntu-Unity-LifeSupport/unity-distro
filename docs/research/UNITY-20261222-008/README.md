# UNITY-20261222-008: a black window covers a locked Unity session while it is not visible

Package: light-locker 1.8.0-3ubuntu4+unity7 (on the published +unity6).

## Change

While a locked Unity session is not visible, or the machine is about to be
suspended, light-locker covers it with a black window. The window goes when
the session is unlocked, or a few seconds after the session is visible
again, so that the lock text can be drawn. It also covers a full-screen
window.

Going back to a locked session shows up to about 4 s of black before the
lock text. Locking itself is not changed. Other desktops are not changed.

## Tests

`make check` during the build, with the new tests run under Xvfb.

On target with the published versions of our other packages: password login,
switching the user, a lock request through logind, Ctrl+Alt+L, the lock from
the panel menu, the idle lock, suspend, and the first unlock after three cold
boots. A wrong password was refused, the right one unlocked the session, and
the desktop came back complete. Also with a full-screen window, a full-screen
video, scale 2, two logical monitors on one screen, and low graphics mode.

Not tested: real hardware and a real second screen.
Details: gate/target-test.txt.

## Publication

- Source: commit 9f62f80 on Ubuntu-Unity-LifeSupport/light-locker branch
  a/UNITY-20261222-008-u7, on the published +unity6 669eb69.
- Build: build/ (chroot snapshot 20261218T000000Z).
- Repository: database backup
  `~/backups/UNITY-20261222-008-20261223T172251Z` (list sha256
  60679220fc4ceeeb1d8b9d75a96208871ecf8f6fefd17cbe5493784bdbf8444c),
  snapshot `unity-resolute-20261222-008`. Against the live
  `unity-resolute-20261221-001` it adds light-locker +unity7 and removes
  nothing (gate/snapshot-diff.txt). The files in the pool have the sha256
  values of the manifest (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json).
