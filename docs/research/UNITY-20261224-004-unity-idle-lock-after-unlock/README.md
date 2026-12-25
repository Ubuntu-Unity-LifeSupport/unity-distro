# UNITY-20261224-004: Unity locks a session again right after it was unlocked

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity27 (on the published +unity25).

## Defect

With another screen locker in use (light-locker, the default here), Unity
takes the idle lock in two steps: when the session manager reports the
session idle it asks the locker to blank the screen and starts a timer of
`org.gnome.desktop.screensaver lock-delay` seconds; when the timer fires it
asks for the lock.

The timer was dropped only by signs of activity that Unity handled before
it fired. When Unity's main loop stood still while the timer became due (the
session on another virtual terminal, or the machine suspended), the timer was
the first thing dispatched once the loop ran again, ahead of the unlock and
the "no longer idle" messages that were already waiting. Unity then asked for
a lock on a session that had just been unlocked, and the user had to type the
password a second time.

Nothing is opened by this: the defect is one lock too many, not one too few.
It needs a lock delay above 0 (the default is 0) and an unlock that falls
between the timer's due time and the moment Unity's loop runs again.

Deterministic reproduction on the released +unity25 (lock-delay 5, idle-delay
10): let the session go idle, switch to a text terminal within 5 s, lock and
unlock the session through logind from there (`loginctl lock-session`,
`loginctl unlock-session`), switch back. Unity asked for a lock 0.60 to
0.76 s after the return, in 4 of 4 valid tries; the session was locked again.
The same order at a resume from suspend (idle, suspend 2 s later, resume):
a lock request from Unity 0.03 to 0.17 s after "no longer idle", 5 of 5.

## Change

`lockscreen/LockScreenController.cpp`:

- A pending idle lock is forgotten when the session is unlocked (Unity's own
  unlock request, or logind's LockedHint going false), not only on activity.
- When the timer fires it no longer asks for the lock itself. It queues a
  second stage at default priority, so that everything already waiting for
  Unity is handled first; the stage asks for the lock only if the session is
  still idle, not locked, and Unity is still the one that delegates. A stage
  that runs more than 1 s late (the loop was held up again) is queued once
  more, at most three times.
- If the session manager still reports the session idle 5 s after such an
  unlock, the idle lock is armed again (blank, then lock after the lock
  delay), so an unlock without any input does not leave an idle session open
  for good.
- Unity's own lock screen (no other locker) is not changed.

Debug lines at `unity.lockscreen` DEBUG: "Idle lock dropped: <reason>",
"Idle lock: locks", "Idle lock: late, queued again", "Idle re-arm dropped:
<reason>".

## Tests

Unit tests (`test_lockscreen_controller`): 21 new, 61 of 61 pass, also under
AddressSanitizer; 9 of the new tests fail on the +unity25 code. Six of seven
hand-made mutants of the change are caught; the seventh (the "still
delegating" test in the stage) cannot be reached with today's wiring and is
proved by no test. The package build's own test step does not run these
tests (they need an X server); they ran in a separate chroot.

On a test machine (VirtualBox, vmwgfx), passive observation only (bus
monitors, kernel uprobe events on the timer's callback and on the stage):

| Row | +unity25 | +unity27 |
|---|---|---|
| Leave to a text terminal with the timer armed, lock and unlock through logind, return | lock request after the return, 4 of 4 | none, 12 of 12; the timer's callback seen once and the stage never in each run |
| Idle, suspend 2 s later, resume, password | lock request at the resume, 5 of 5 | none, 10 of 10 |
| Idle lock on a visible session | comes | comes in every run (66 probed runs); stage 0.07 to 0.47 ms after the timer without load |
| Lock, more than the idle delay behind the greeter, password | open | open, no second lock |
| Unlock that reaches an idle, visible, unlocked session; no input | - | armed again after 5.00 s, locked after the lock delay; with a key in between: not armed |
| Unity's own lock screen | locks, blanks | locks, blanks, opens |

Most rows ran while the machine also carried unreleased candidates of two
other packages. A last round ran with every other package as published and
only unity replaced: idle lock 3 of 3, lock and password 5 of 5 open, a real
Ctrl+Alt+L, suspend 3 of 3, the text-terminal row 3 of 3, Unity's own lock
screen; the process list equal before and after.

## Limits

- With the screen blanked and windows that redraw all the time, compiz spends
  about a second in each paint on this virtual machine and every source of
  its loop waits for it, before and after the change. The stage then came one
  paint after the timer in 9 of 45 runs; by the code it can be up to four.
  Under the same load IDLE to the lock took up to 1.34 s on +unity25 and up
  to 2.20 s on +unity27. The screen is already blank in that time.
- An "idle" message that was waiting from before an unlock can still make
  Unity ask the locker to blank the screen right after the unlock (seen
  twice, once on +unity25). No lock followed. Not made and not removed by
  this change.
- At a resume the stage can run ahead of a message that is still in the
  socket (1 of 10 runs); it met a locked session there and did nothing.

## Build

Source `30e6645e` on Ubuntu-Unity-LifeSupport/unity branch
`b/UNITY-20261224-004` (five commits on `49476adf`), native. Built on
2026-12-24 on chroot snapshot 20261218T000000Z with our nux +unity3 as build
dependency; the tested binaries are that build. No new binary package names.

## Publication

- Source: `30e6645e` pushed as Ubuntu-Unity-LifeSupport/unity branch
  `b/UNITY-20261224-004`.
- Repository: database backup
  `~/backups/UNITY-20261224-004-20261225T152034Z` (list sha256
  9a913cc02743bb433e4830d34562704c375f46037bb63022eb064ad0093e9f13); snapshot
  `unity-resolute-20261224-004` on the live `unity-resolute-20261223-002`;
  the diff shows unity's ten binaries and the source and nothing else
  (gate/snapshot-diff.txt); pool files equal to the build manifest
  (gate/pool-check.txt); version safety SAFE (gate/version-safety.json).
- May's word for this release: 2026-12-25, through the coordinator.
- Published 2026-12-25T15:24:25Z as snapshot `unity-resolute-20261224-004`.
  Check from the repository on the test machine: gate/target-verification.txt
  (PASS). It takes effect at the next login.
