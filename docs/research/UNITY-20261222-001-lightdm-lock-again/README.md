# UNITY-20261222-001: lightdm, locking a seat again

Package: lightdm 1.32.0-6ubuntu4+unity4 (on the published +unity3 `9c73141`).

## Problem

When a seat was locked again while its greeter was starting or waiting for a
password, LightDM did not always end up with one working greeter:
- the greeter could take about 12 seconds to appear;
- the correct password could be asked for twice;
- a login that was never finished could stay behind, with its X server, and get
  in the way of a later login.

## Fix

`0011-seat-keep-one-greeter-when-the-seat-is-locked-again.patch`:
- a greeter that is still starting is kept and gets the new hints;
- a greeter's unfinished login is stopped together with the greeter;
- `Session.Lock` returns an error when the seat can't be locked.

`0012-seat-don-t-wait-for-a-stuck-display-server-when-lock.patch`: if the
greeter's display server is not ready 20 seconds after its start, the next lock
starts another one.

This also closes UNITY-20261220-005 (the password asked for twice).

Reported to LightDM on 2026-12-29:
[ubuntu/lightdm#516](https://github.com/ubuntu/lightdm/issues/516),
[ubuntu/lightdm#517](https://github.com/ubuntu/lightdm/issues/517),
[ubuntu/lightdm#518](https://github.com/ubuntu/lightdm/issues/518).

The upgrade does not restart LightDM. **The change takes effect only after a
reboot** (or a restart of the display manager, which ends the session).

## Checks

LightDM's own test suite, run by hand in a chroot, twice on each version, the
new tests at least five times (the package build does not run the suite):

| | +unity3 | +unity4 |
|---|---|---|
| existing tests (318) | 318 pass | 317 pass |
| new tests for this change (15) | 1 pass, 14 fail | 15 pass |

- The difference in the existing tests is `session-greeter-reconnect`, which
  depends on timing. Repeated 20 times it failed 13 times on +unity3 and 11
  times on +unity4.
- One of the new tests passes on both versions; it guards the new behaviour.
- Three more tests are switched off in lightdm's own test list and have no test
  program; they are not counted.
- The new tests are not in the package yet.

On the target, with our published packages, +unity3 compared with +unity4
([gate/target-test.txt](gate/target-test.txt)):

| | +unity3 | +unity4 |
|---|---|---|
| two lock requests in a row: first request to the greeter's connection (lightdm.log) | 11.8 s (1 run) | 1.5 to 2.8 s (6 runs) |
| locked again over a password prompt: right password needed | twice (2 runs) | once (5 runs, a wrong one refused first) |
| unfinished login and X server left behind | yes (2 runs) | no (3 runs) |

In all, 18 runs on +unity4 had two lock requests in a row, sent in three
different ways (6 each): each time one greeter, one password and nothing left
behind.

Also checked on +unity4: logout and login, switching to a
second user and back, lock and unlock from the keyboard, the log-out dialog and
when idle, a wrong password, Ctrl+Alt+F7 back to the locked session, suspend. No
assertion in the log. For the keyboard, dialog and idle locks the state was read
by the tester; the kept record is lightdm.log.

A login screen (lightdm-gtk-greeter) that ends unexpectedly while the session is
locked, on the other test machine:

| | +unity3 (2026-12-26) | +unity4 (2026-12-27) |
|---|---|---|
| what follows | the screen stays black, no new login screen in the 24 s watched (1 run, process ended with SIGKILL) | a new login screen starts by itself after 2.4 to 2.5 s (3 of 3 runs, process ended with SIGSEGV) |

The two columns differ in more than lightdm: the signal, and light-locker (+unity7
on the left, +unity9 on the right). LightDM sees the end of the process in both.
On +unity3 the session was still locked at the end; the password was not tried in
the record. In the three runs on +unity4 the session stayed locked throughout, a wrong
password was refused and the right one opened it. The times are from the
signal to the start of the new login screen's process; from the moment the old
process was gone it is 1.1 to 1.2 s.

Limits:
- The 20 second limit is for the display server only, and it takes another lock
  request to replace it. A greeter process that hangs before it starts is kept.
- `session-cleanup-script` now also runs for a login that was not finished.
- Tested in the suite only: a display server that does not get ready, and locking
  at the login screen.
- Not tested: guest sessions, remote seats, greeters other than
  lightdm-gtk-greeter.

An independent review is in [verifier.md](verifier.md): PASS WITH NOTES.

## Publication

- Source: commit 6764782 on Ubuntu-Unity-LifeSupport/lightdm branch
  `b/UNITY-20261222-001`, on the published +unity3 9c73141.
- Build: build-gate/ (chroot snapshot 20261218T000000Z, no extra packages).
- Database backup: `/home/claude/backups/UNITY-20261222-001-20261229T120833Z`, 14 files, complete, equal to live; list sha256 `b39186892ef6dfb82414697e5de0dcc5fa10580b633b57d5998e395ae13ce1c7`.
- Snapshot `unity-resolute-20261222-001`: the live `unity-resolute-20261229-001` plus the source, seven .deb and three
  .ddeb of +unity4, nothing removed or changed (gate/snapshot-diff.txt); pool files equal the manifest
  (gate/pool-check.txt).
- New binary names against the live publication: none.
- Published 2026-12-29T12:14:58Z; check on the target after a reboot: PASS (gate/target-verification.txt).
- Correction, 2026-12-29: "no new crash file" in gate/ rests on file names alone, and a second crash of the same program
  keeps the name. The saved journals of both boots of the check after the publication show no segfault and no end of the
  desktop's service; they would not show another kind of end of a smaller program.
