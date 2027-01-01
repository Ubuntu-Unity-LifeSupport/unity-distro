# UNITY-20261225-002: the login screen comes soon after the return to a locked session

Package: light-locker 1.8.0-3ubuntu4+unity10, on the published +unity9. NOT PUBLISHED.

## What changes for the user

- Coming back to a locked Unity session (from the login screen with the VT keys, or from a text console after the idle
  lock was taken there), one had a black screen for 11 to 13 s that did not react to keys. Now the login screen comes
  after 1.1 to 4.9 s, in the middle about 2.6 s.
- When a session is unlocked, light-locker drops what it still wanted to ask of the display manager. Before, the login
  screen could come up once more over the session just opened. On every desktop.
- The new version runs from the next login.

## Causes and changes

| Patch | Cause | Change |
|---|---|---|
| 0022 | After the return light-locker showed its own window for 10 s before it asked for the login screen. In Unity the shell's black cover can hide that window. | In a Unity session it asks after about one second. The 10 s timer stays as the repeat. Given up when the session is unlocked or left again in that second, or the lid is closed. |
| 0023 | A request that waited for its timer, or a lock put off until the screen comes back on, survived an unlock. | Both end at the unlock. |
| 0024 | After a moment in which light-locker did not run, a timer that was due went before messages that had arrived earlier, an unlock among them. | The two timers that ask for the login screen let waiting messages go first. The timers that lock keep their priority. |
| 0025 | With a lock put off until the lid is opened, the opened lid was not noted for the timer that brings the login screen. | It is noted first. |
| 0026 | Locks come from two buses that have no common order. | Before a lock of the session's side light-locker handles what logind has sent so far; it waits at most 0.2 s for the answer. |

`Breaks: unity (<< 7.7.1+26.04.20260306-0ubuntu3+unity30)`: with an older unity the quick return could lock the session
again or turn the screen black after the right password (repaired by UNITY-20261224-004 and UNITY-20261225-007).

## Tests

`make check` in the package build: 9 of 9 test programs. Hand-made faults in the new functions: 17 of 18
caught; the one left makes no difference.

The rows ran with test packages. The last of them (2026-12-28) and the release build have the same program code and data,
compared section by section; build id, changelog and version differ.

On a test machine (VirtualBox), test packages with the code of this version unless said; unity +unity30 or +unity31:

| Row | Result |
|---|---|
| Lock, return, right password, counted with a recorder on the system bus | 302 of 302 open after one password, no second lock, no stall (code before patches 0025 and 0026); 25 of 25 with the final code |
| The same on +unity9 | 301 of 301 open; to the login screen 11.0 to 13.2 s |
| Time from the return to the login screen | 1.4 to 4.9 s in 277 returns, 4 of them over 4.0 s |
| Idle time held off by a program, then released, while a text console is in front | no lock while held; locked after it; one password |
| A lock asked for right after an unlock | locked, one password: 5 of 5 |
| Unlocked while a request to the display manager waits | open, nothing sent afterwards: 3 of 3 |
| Lock with the log-out dialog open; with the keyboard taken | locked, one password (1 run each) |
| Suspend | locked before the sleep, one login screen, one password: 3 of 3 valid runs |
| Xfce, lock after the blank; late locking and an unlock | locked in time 3 of 3; nothing sent later 3 of 3 |

With the release build itself, 2026-12-30, unity +unity32 and the published packages of that morning:

| Row | Result |
|---|---|
| Lock, VT key back to the locked session | the login screen is there again after 1.1 to 2.1 s, one password: 5 of 5 |
| Idle lock on a text console, return, right password, with the recorder | 25 of 25 open after one password, no second lock, no stall; login screen after 1.9 to 3.3 s, in the middle 2.65 s |
| A second lock right after an unlock | locked, one password: 2 of 2 |
| Lock by the key; log-out dialog open and idle on a text console; suspend | locked, one password (1 run each) |
| Low graphics switched at about the moment of the lock, so that the shell is loaded again | locked, one password: 4 of 4 |
| smoke.sh before and after | no difference |

## What the rows do not show

- That patch 0026 changes an order: in every run the unlock had been handled before the lock arrived. That rests on its
  test program (test-catch-up) alone.
- Patch 0025: no test and no row, by reading only. It moves one line, so that light-locker always notes an opened lid.
  Without it, outside Unity, a session locked with the lid closed could stay on light-locker's own window when shown
  again, without a login screen. The test machine has no lid; a row would need Xfce and a stand-in for the power service.
- That patch 0024 ends the stall seen once with an earlier test build: it did not come back, with or without the patch.
- Real hardware, two screens, a suspend while a text console is in front.

## Known limits

- light-locker can wait up to 25 s when logind or UPower answers its first question and not the next one. Rare; not new
  in kind.
- If a lock and a later unlock both wait after such a moment, the session is locked once more after a right password.

## Publication

Published 2027-01-01 13:52 UTC, snapshot unity-resolute-20270101-ll10. Checked afterwards: gate/live-check.txt. Source: commit 4741258 on Ubuntu-Unity-LifeSupport/light-locker branch `b/UNITY-20261225-002`, on the published
+unity9 479a6f6. Build: build-gate/ (2026-12-30, chroot snapshot 20261225T000000Z, no extra packages).
Rows with the release build: done on 2026-12-30, see "Tests"; a short round with the last package on 2027-01-01 (gate/target-test.txt).
Database backup before the repository steps: `~/backups/UNITY-20261225-002-20270101T134105Z`. Snapshot unity-resolute-20270101-ll10 on the live unity-resolute-20270101-016; the difference is light-locker, its debug symbols and its source. No new binary names. After the update a person has to log out and in again.
