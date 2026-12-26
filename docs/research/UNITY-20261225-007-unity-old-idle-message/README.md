# UNITY-20261225-007: the screen goes black again after the right password or a return from another console

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity30 (on the published +unity29).

## Defect

With another screen locker in use (light-locker, the default here), unity takes the idle lock itself: when the
session manager says "idle", unity asks the locker to blank the screen and, after the lock delay, asks for the
lock. It did so the moment it HANDLED the "idle" message. But unity does not run while its session is not shown
(another console in front, or the login screen), so a message sent in that time is handled only at the return,
however old it is: unity then blanked a session that the user had just come back to.

What a user saw: the desktop appears, after the right password or after switching back from a text console, and
about a second later the screen goes black and stays black until a key or the mouse is touched.

Deterministic reproduction on the published stack (unity +unity28, light-locker +unity7, lightdm +unity3; idle
delay 10 s): press a key, switch to a text console within 3 s, wait until the idle delay has ended there, switch
back without touching anything. In 13 of 13 runs (with a lock and unlock through logind while the session was
hidden, and with locking disabled) unity asked for the blank 0.44 to 1.30 s after the return. In 12 the screen
stayed black until the script's key 9 to 10 s later and no lock followed; in 1, where no key was sent, it stayed
black, a new idle message came 10.4 s after the return and unity locked the session. With lock delay 0 a lock at
the return itself was prevented only by the "no longer idle" message that the session manager sent 0.5 to 1.5 s
after the return.

## Change

`lockscreen/LockScreenController.cpp`, `UnityCore/GnomeSessionManager.cpp` (one new call):

- Unity acts on an "idle" message only on the session manager's present word: it reads the session manager's
  status and blanks and arms the idle lock only if the answer is "idle" and nothing has happened since the
  question (a later message, an unlock, the session hidden or shown, the locker un-blanking).
- For 3 seconds after unity learns that its session is shown again, or was unlocked, or that the locker has
  un-blanked, it asks nothing and blanks nothing: the session manager itself needs up to about 2 seconds to
  notice a return. An "idle" message handled in that time is asked about at its end.
- A question that an event made void is put again where the session could still be idle (at a return, after an
  unlock through the existing 5 s re-arm, when the locker un-blanks, when the screen saver's owner changes), so
  that a user who is really away still gets the lock.
- No answer is asked for again, three more times; then unity blanks and locks as before (the safe side).
- Unity never tells the locker to un-blank. Unity's own lock screen and the lock screen's screen reader and
  on-screen keyboard mode are unchanged.

## What it costs

- An idle time that ends within 3 s after a return, an unlock or the locker's un-blank is blanked and locked up to
  3 s later.
- If the session manager does not reply at all (never seen), the idle lock comes up to 12 s later (up to 15 s when
  the 3 s apply as well). Unit tests and the code's bound only.
- New: when the locker un-blanks and the session manager still says "idle" 3 s later, unity blanks again and starts
  the lock delay anew (before: nothing happened until the next idle message).
- A lock armed 1 s or more before unity learns of the return is kept and asked for at a return without an unlock,
  as before. Unit test only.
- One narrow way to the old blank remains: if unity handles the old "idle" message before it has learnt that its
  session was hidden, the session manager (which has not noticed the return yet) answers "idle", and that answer is
  handled before unity learns of the return, the screen is blanked and stays so until input, and the lock request
  can follow: with lock delay 0 at once, unless unity learns of the return before the lock's timer runs; with a
  longer delay, when more than 1 s passes before unity learns of the return and "no longer idle" does not come
  before the delay ends. A lock armed in that way less than 1 s before unity learns of the return is dropped and
  asked about again. Not seen in 75 runs of the return rows (unity always
  handled the hide first); one unit test, no row on the machine.
- With the lock screen's screen reader or on-screen keyboard mode (the legacy mode) the code path is unchanged: in
  that mode the defect remains.

## Tests

Unit tests: lock screen controller 94 (33 new), session manager 69 (5 new, the real class against a test object
with the status property), all pass; the controller's 94 also under AddressSanitizer; 21 hand-made mutants of the change, each caught
by a named test. The package build runs no unit test at all (its log: "Tests disabled"); they ran in a separate
chroot. They ran on commit 1c645d14 (on +unity27); the built source fbfc7bc7 differs from it in five files, all from the
merged +unity28 and +unity29 and the changelog (plugins/unityshell/src/unityshell.cpp, UnityshellPrivate.cpp and .h,
tests/test_unityshell_private.cpp, debian/changelog); lockscreen/, UnityCore/, shutdown/ and the three test files
of this change are identical (git diff empty). Run again on the merged tree (2026-12-26 04:50Z): no object was compiled, one of the two test programs was linked
again; 94 of 94 and 69 of 69 pass.

On a test machine (VirtualBox), passive observation only, every other package as published:

| Row | before (+unity28 unless said) | after (+unity30) |
|---|---|---|
| The idle delay ends while the session is not shown; lock and unlock through logind; return | blank at the return, 8 of 8 | none, 20 of 20 |
| The same with locking disabled | blank at the return, 5 of 5 | none, 10 of 10 |
| Blank, a key 5 s later, 60 s watched (lock delay 30) | one un-blank, key not lost, 10 of 10 | the same, 10 of 10 |
| The same with locking disabled, 30 s | 5 of 5 | 5 of 5 |
| Ordinary idle lock on a visible session (lock delay 0 and 5 s) | locks 20 of 20 and 20 of 20; idle message to blank, median 2.0 and 2.5 ms; to the lock request 0.355 and 5.373 s | locks 20 of 20 and 20 of 20; 5.0 and 4.0 ms; 0.353 and 5.351 s |
| The same with windows that redraw all the time | locks 10 of 10 and 10 of 10 | locks 10 of 10 and 10 of 10 (a full-load package build ran on the host beside it) |
| Unlock without input on a visible idle session | blanked again after 5.00 s and locked, 3 of 3; with a key: not, 3 of 3 | blanked again after 5.01 s and locked, 3 of 3; with a key: not, 3 of 3 |
| The first row with three windows that redraw all the time | - | none, 5 of 5 |
| The rows of UNITY-20261224-004 once each: lock and password 5, a real Ctrl+Alt+L, suspend and resume 3, its off-console row 3, Unity's own lock screen | - | all as there: one password opens, no lock request of unity after an unlock |
| The first row with a test-only build of the locker that switches back to the session at once, or 250 ms after the return (not a released package), lock delay 0 | the blank after the unlock, until input, 15 of 45 (7 of 20 on +unity27, 8 of 25 on +unity28; the same lock screen code) | none, 40 of 40 |
| Short form on the published +unity29 (first row 3, idle lock 5, blank and key 2) | blank at the return 3 of 3; locks 5 of 5; 2 of 2 | - |

## Limits

- Unity logged no "no answer" and no "late answer" in the whole time of the rows (journal of the machine,
  01:40 to 04:50Z, and the debug lines of the ten later suspend runs): the session manager answered every question at once.
- The session manager's "no longer idle" came 0.49 to 1.52 s after a return from another console (38 runs), 0.76
  to 1.36 s after an unlock at the login screen (45 runs) and 0.97 to 2.07 s after an unlock that followed a resume
  from suspend (13 runs: 3 in row R, 1.38 to 2.00 s, the host's load not recorded; 10 on a quiet host, 0.97 to 2.07 s,
  median 1.17 s). These are times after logind's Unlock. Unity's 3 s start later, when unity itself handles the
  unlock, which it can do only once its console is shown again: in the 10 quiet runs that was 1.20 to 2.62 s after
  the Unlock, and "no longer idle" was already there each time (0.17 to 0.55 s earlier). For the rows without a
  system bus record (ordinary idle lock, blank and key) the lag cannot be computed.
- If "no longer idle" ever comes later than the 3 s: unity asks at their end, is told "idle", blanks and arms the
  lock as before this change; with lock delay 0 the session locks again about 3 s after unity has handled the unlock, once. That is the
  old behaviour for that one unlock, on the locked side. Unit tests only (a session that stays "idle" after an
  unlock or a return is blanked and armed once at the end of the 3 s); never seen on the machine.
- A comment in the source says "up to 1.9 s after logind's Unlock in the measurements"; that was the largest value
  known when it was written, not the largest measured (2.07 s).
- Not covered by the 3 s and by no row: a resume from suspend with locking disabled (the session is neither hidden
  nor unlocked).
- The cost on an ordinary idle lock was 2 to 3 ms in the medians (criterion fixed before the runs: 100 ms).
- compiz did not abort (UNITY-20261226-001) in the whole time of the rows, "before" and "after" (journal of the machine, 25.12 22:55Z
  to 26.12 04:50Z: no abort line).
- Not tested: a session manager that is present and never replies (unit tests and the code's bound only); real
  hardware.

## Build

Gate build of 2026-12-26 01:16 to 01:35Z, chroot snapshot 20261225, our nux +unity3 as extra packages; ten binary
packages, no new name. Built on the published +unity29, whose source is merged unchanged.

## Not run

- Fail closed on the test machine (a session manager that does not answer): no process is stopped there; unit
  tests and the code's bound only.
- The first row under the redraw load has no "before" half of its own; the unloaded "before" stands for it.
- Further rows are kept with the task's other records for now.
