# Verifier: UNITY-20261222-001, lightdm 1.32.0-6ubuntu4+unity4

Result: PASS WITH NOTES (independent verifier; code, build and first target rows 2026-12-22, second target round
2026-12-27). Finding: PATCH_CORRECT. Review status REVIEWED: the verifier read the code and the supplied logs, operated no
test machine, built nothing and ran no test. All rows from the test machines are the tester's.

## Code and build (package commit `6764782` on `9c73141`)

- The difference is two new patches, two lines in `series` and a changelog entry. Both patches apply cleanly.
- Causes: a greeter that is still starting is no longer replaced, and a greeter's unfinished login no longer outlives it.
  Both are repaired in `seat.c`, which owns these objects.
- Ownership and order, by reading: the references on the copied session list, the display server and the unfinished login
  are each released once; a nested stop is safe; a replacement greeter that has been stopped is not started. A login that
  has been handed over for starting is no longer held by the greeter, so the new stop cannot reach it.
- Other paths, by reading: guest sessions, remote seats, resettable and in-session greeters, a greeter sharing its display
  server with the session, stopping the seat. No regression found that blocks.
- Build manifest: commit and tree match; the 15 artifact hashes, the log hash and the chroot hash were recomputed and are
  equal. `debian/` of the source package equals the commit.
- Build log: successful, all 11 patches applied, no compiler warning in the changed files.
- Against +unity3: maintainer scripts, file lists, owners and modes are equal; only the daemon's code differs.
- The package build does not run the test suite. The suite's counts in the card (318 existing tests, 15 new ones, on both
  versions) agree with the per-test results and exit codes of the runs by hand. `session-greeter-reconnect` is unstable
  on both versions, so its failure is not evidence of a regression.

## Target rows of 2026-12-22

- The daemon that ran is the one in the built package.
- The logs support the direction of every row of the comparison with +unity3. The notes of this review asked for times with
  a stated definition, for the tests that cannot run to be named, for the keyboard, dialog and idle locks to be marked as
  the tester's observations, and for further limits. The card has them.

## Target round of 2026-12-27, recomputed from the raw logs

With lightdm +unity4 and the published light-locker +unity7, everything else as published; times from the bus monitor's and
the journal's own stamps:

| row | recomputed |
|---|---|
| lock after the upgrade, before the reboot | the old daemon still ran; one login screen, one password |
| two lock requests in a row, 3 runs | both requests reached LightDM, 0 to 1 ms apart; one login screen, one password each |
| locked again over a password prompt, 3 runs | the login screen was replaced; the right password was needed once each |
| key back to the locked session's console | still locked in all 5 readings; the same login screen came back; one password |
| suspend | session marked locked 0.09 s after the sleep was announced, 0.76 s before the kernel's suspend entry; one password |
| lock with a wrong password first | one lock, one login screen, one refusal, then the right password opened |
| second user and back, logout, login | each password accepted once |

With light-locker +unity9 installed the same rows, except the wrong password, had the same outcome in one run each. In the
row with two lock requests light-locker +unity9 passed only one of them on to LightDM, so for LightDM that row is an
ordinary lock.

No critical message and no assertion in LightDM's log of the round; no crash in the journal; no failed unit in the two
state listings taken after the rows.

A login screen that ended while the session was locked (other test machine): on +unity3, 1 run, no new login screen until
the end of the record about 24 s later, and the session still locked. On +unity4, 3 runs, a new login screen 2.4 to 2.5 s
after the signal, which is 1.1 to 1.2 s after the old process was gone; the session stayed locked, a wrong password was
refused and the right one opened it.

## Resting on the tester's word

- That Ctrl+Alt+L was pressed twice in the keyboard row (the log shows one lock).
- That no new crash file appeared, and the comparison of the installed packages with the published ones after the first
  step of the round. The versions of the five packages concerned are in the head of each scripted row.

## Limits

- Not covered by any target row: a display server that does not get ready, locking at the login screen (both in the test
  suite only), guest sessions, remote seats, greeters other than lightdm-gtk-greeter. Conclusions about these come from
  reading the code and from the suite.
- A greeter process that hangs before it starts is kept by a further lock; the 20 second limit covers the display server
  only. The card says so.
- Two virtual machines, most rows of the second round with one run.
