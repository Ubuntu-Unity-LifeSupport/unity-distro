# UNITY-20261221-001: lock fallback asks again until the session is locked

Package: unity-session 49.4+unity14 (on the published +unity13).

## Change

unity-session-lock-fallback locks a Unity session when no screen locker
did. Two parts of it change:

- The hook that runs before a suspend divides its five seconds between
  its calls. When the display manager does not answer, it also asks
  logind for a lock. It reports a lock only after it has seen the
  session locked or no longer in front, and otherwise says how far it
  came.
- The service that watches lock requests asks the display manager again
  for as long as a request is open. Before, it asked once for each
  request.

Nothing changes when the screen locker (light-locker) takes the lock
itself, which is the usual case. The settings that turn locking off are
honoured as before.

The hook does not hold up a suspend for more than a few seconds. A lock
request that is still open by then is carried out by the service after
the resume.

## Tests

Unit tests of the hook and the service with stand-ins for logind and the
display manager.

On target after a reboot, with the published versions of our other packages
(unity 7.7.1+26.04.20260306-0ubuntu3+unity25, lightdm
1.32.0-6ubuntu4+unity3, light-locker 1.8.0-3ubuntu4+unity6): Ctrl+Alt+L,
the lock from the panel menu, the idle lock, a lock request through logind,
suspend, and suspend with the log-out dialog open; some with autologin, some
with a password login. Every lock was checked with logind's session state. A
wrong password was refused, the right one unlocked the session, and it
stayed unlocked.

A display manager that answers late or not at all was tested too; the
session was locked afterwards each time. The same build ran the same cases
earlier with unity +unity24. The hook needs about the same time as before
(1.4 to 1.9 s). Details: gate/target-test.txt.

## Publication

- Source: commit 7b250e7 on Ubuntu-Unity-LifeSupport/unity-session
  branch a/UNITY-20261221-001-u14, on the published +unity13 4be6ea4.
- Build: build-gate/ (chroot snapshot 20261218T000000Z).
- Repository: database backup
  `~/backups/UNITY-20261221-001-20261222T062505Z` (list sha256
  a6a27077cfc3ba01df08ffe3e7699a23ae8e58442d566236bb561155a535b66c),
  snapshot `unity-resolute-20261221-001`. Against the live
  `unity-resolute-20261222-004` it adds unity-session +unity14 and removes
  nothing (gate/snapshot-diff.txt). The files in the pool have the sha256
  values of the manifest (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json).
