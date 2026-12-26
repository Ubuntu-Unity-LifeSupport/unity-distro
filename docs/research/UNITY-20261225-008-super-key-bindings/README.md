# UNITY-20261225-008: a key pressed right after Super was sometimes typed into the window

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity29 (on the published +unity28), published 2026-12-26T01:44:01Z; live check: `gate/target-verification.txt`. Found by the live check of
UNITY-20261225-004. Test machine: VirtualBox, the fully published stack, 2026-12-25. Raw output: `raw/`; scripts:
`tests/`; picture sheets: `pictures/`. Keys are pressed on a uinput keyboard; the traces are passive (bpftrace
uprobes in compiz and a kernel probe on the input events).

## What the user saw

Super and a letter or a digit pressed quickly one after the other, as one rolls a shortcut, sometimes did not open
the lens or the launcher's application: the letter or digit was typed into the focused window instead. Holding
Super a little longer before the key always worked. It did not depend on the keyboard layout.

Reported for Unity since 2012: LP #994161 ("Unity Super+[1-9] shortcuts to switch apps don't work consistently when
pressed quickly", Confirmed, no patch or branch), LP #1105249 (2013, Super+A/M/F: the letter goes to the terminal),
LP #1017887 (`raw/lp-search.txt`; the first two pages reread on 2026-12-25; GitLab merge requests, AUR and Gentoo
overlays could not be reached).

## Measured before the change

- By screenshots, no tracer, us layout, no layout switch, 32 presses per row (Super, then A after 0.02, 0.05, 0.15
  and 0.3 s): missed 7 of 32 on +unity25, 10 of 32 on +unity27, 12 of 32 and 3 of 32 in two sessions on +unity28
  (`raw/t8-ns1-read.txt`, `raw/vrow-run1.txt`).
- By the kernel's event times (`raw/t8-l1-gaps.txt`): with 81 to 84 ms between Super and the key, unity received
  the lens key A 1 time in 8 and the launcher key T 2 times in 8; with 331 ms and more, 16 of 16.
- The main row (`tests/row1.py`, `raw/before-row1-read.txt`; a settings window open; the lens key A and the
  launcher's 4, which focuses the running settings and opens no window; 8 presses per cell; script gaps 0.02, 0.05,
  0.15, 0.3 s): A acted on 8, 6, 3, 8 of 8; 4 acted on 7, 1, 7, 8 of 8.

## Cause

Read in the code, then traced.

- `UnityScreen::showLauncherKeyInitiate` runs on every press of Super and calls `EnsureSuperKeybindings()`, which
  removed every Super+key action and then created them all again (the launcher's numbers and letters in four
  variants each, and the lens letters).
- In compiz, removing an action ungrabs its key (`XUngrabKey`) and adding one grabs it (`XGrabKey`), each after a
  round trip to the server. The Super press itself is replayed, so nothing holds the keyboard meanwhile.
- unity's `show_launcher` binding is Super alone, and for such a binding compiz already grabs every key with Super.
  The per-key grab repeats that; the per-key ungrab at the next Super press takes away the only grab the server has
  for that key, until the per-key grab puts it back. A key that arrives in between goes to the focused window.
- Traced (`raw/before-row1-read.txt`): per Super press 96 to 100 `XUngrabKey` and 96 to 100 `XGrabKey` calls; for
  the key's own code four of each for A (one per ignored-modifier combination) and eight for the digit 4 (the plain and the Shift binding share its key). Every traced miss has the key inside the
  time between its ungrab and its re-grab; the hits at the same gap had that time elsewhere (`raw/t8-l1-gaps.txt`).
- On the first Super press of a session nothing is removed yet: 0 ungrab calls for the key, and the key at 81 ms was
  received (`raw/before-first-read.txt`, one press).
- The functions involved are the same text as in Ubuntu's unity 7.7.1+26.04.20260306-0ubuntu3 and compiz
  1:0.9.14.2+25.10.20250930-0ubuntu3 (`raw/stock-compare.txt`); by reading, stock behaves the same. Not run on a
  stock machine. The call from the Super press dates from 2011 (lp:unity rev 1520).

## The change

`EnsureSuperKeybindings()` now creates the new actions first and removes the old ones afterwards
(`plugins/unityshell/src/unityshell.cpp`, commit `3c877dac`, +7 -4 lines by `git diff --numstat`). compiz counts its key grabs: adding an
action for a key and modifier mask it already holds only raises the count, and removing one only lowers it while it
stays above zero. So a key that is bound before and after the press is never ungrabbed and costs no request; a key
that is no longer bound is released as before, after the new ones are in place. No change to compiz, no new state.

Why the bindings are still re-made at every press: three things can differ between two presses (the launcher's
icons, the lenses, and the key code behind a letter after a layout change), and re-making covers all three.

Weighed and not taken: re-making only on change, with listeners on those three (more code, and a stale binding if
one is missed); holding the keyboard while re-making (the Super tap depends on the replay); narrowing the window in
compiz (does not close it); dropping the per-key actions (breaks a `show_launcher` binding that is not a modifier
alone). An extra call at session start is not needed (see the first press above) and would build the Dash's view
early.

If creating the new list failed halfway (an exception), the old actions would now be dropped without being removed,
where before they had been removed first. No path there throws, as far as read.

## After the change (test build of +unity29 on target; hashes of the five installed files equal on both sides)

| Row | Before (+unity28) | After (+unity29) |
|---|---|---|
| Main row, lens key A, acted on, gaps 0.02 / 0.05 / 0.15 / 0.3 s | 8, 6, 3, 8 of 8 | 8, 8, 8, 8 of 8 |
| Main row, launcher key 4 | 7, 1, 7, 8 of 8 | 8, 8, 8, 8 of 8 |
| `XUngrabKey` / `XGrabKey` calls per Super press | 96-100 / 96-100 | 0-4 / 0-4, all for Escape (the overlay's cancel key); none for a shortcut key |
| First Super press of a session, key at 81 ms | received; 0 ungrab, 4 grab for the key | the same |
| 200 presses, key 0.05 s after Super, A and 4 in turn | not run (the main row is the before) | 200 of 200 received and acted on |
| CapsLock on, quiet builder, A / 4 | 4, 2, 3, 4 / 3, 1, 4, 4 of 4 | 4, 4, 4, 4 / 4, 4, 4, 4 of 4 |
| NumLock on, quiet builder, A / 4 | 4, 2, 2, 4 / 4, 0, 4, 4 of 4 | 4, 4, 4, 4 / 4, 4, 4, 4 of 4 |
| fr and us: the key of "a" | 38 released and 24 grabbed at the first press after the change, and back; the lens opens with the right key | the same, with 8 calls instead of 96 |
| Lock (Super+L) and unlock | no grab calls and no keys while locked; after the unlock the quick first press was received, and of the four presses at 0.3 s around the lock three were not (a build was running) | no grab calls and no keys while locked; all five presses around the lock received |
| compiz restarted in the session | not run | 16 of 16 received and acted on |
| Launcher switcher: Tab tapped 1, 2, 4 times with Super held | first icon, Writer, Impress selected; Escape cancels | the same |
| Super, then Shift+4 / keypad 4 / Shift+keypad 4, at 0.05 and 0.3 s, 3 each, traced | received 6, 4, 6 of 6 (keypad 4 at 0.05 s: 1 of 3); 96-100 calls per press | 6, 6, 6 of 6; 0-4 calls per press |
| The 33 lens rows of UNITY-20261225-004 (us, ru, gr and the other layout sets) | the read of +unity28 from that task | 33 rows read, none differs |
| Lock by idleness, then the password | locks, unlocks, stays unlocked (three runs) | the same (three runs) |
| Plain Super tap, desktop focused, Dash opened, of 120 without a tracer | 108 | 112 |
| The same with the key probe, of 60: taps held under 250 ms / held 250 ms or more | 59 of 59 opened / 0 of 1 | 54 of 54 opened / 0 of 6 |

Files: `raw/after-row1-read.txt`, `after-first-read.txt`, `after-many-read.txt`, `beforeq-caps-read.txt`,
`beforeq-num-read.txt`, `after-caps-read.txt`, `after-num-read.txt`, `before-layout-read.txt`,
`after-layout-read.txt`, `before-lock-read.txt`, `after-lock-read.txt`, `after-restart-read.txt`,
`before-switcher-read.txt`, `after-switcher-read.txt`; the whole after run with the install and both smoke checks:
`raw/install-after-run.txt`. (The first CapsLock, NumLock and lock rows of the before were taken while a build ran
on the builder, `raw/before-caps-read.txt` and `before-num-read.txt`; the table uses the repeat on a quiet builder.)

The variants rows: `raw/b28-variants-read.txt`, `a29-variants-read.txt` (`tests/variants.py`; the digit 5 with Super,
also in those rows, was received by unity 6 of 6 on both; the keypad key arrives as key code 83, so the reads'
"key 84" column says nothing about it). The lens rows: `raw/lens2-h1-after-unity29-read.txt`
against `raw/lens2-g2-after-unity28-read.txt`. The lock by idleness was run with the idle time set to 20 s for the
row and put back afterwards.

The plain Super tap (`raw/tap-rows.txt`, `tests/tap.py`; 30 taps asked at 0.08 s and 30 at 0.15 s per row): without
a tracer 29+26 and 28+25 of 30 before, 30+29 and 26+27 after; the first pair of each ran beside a one-core build,
the second on a quiet builder. unity takes a release as a tap when Super was held less than 250 ms. With a kernel
probe on the key events only (`tests/keyonly.bt`, `raw/b28-tapk-read.txt`, `a29-tapk-read.txt`), every tap that did
not open the Dash had Super held 250 ms or more as the kernel saw it (252 to 458 ms: the uinput helper released
late), on both builds, and no tap held shorter failed. So the 7 probed misses are holds made by the test keyboard,
not taps that unity lost; for the 20 misses of the rows without the probe there is no hold time, and the same
cause is inferred, not measured. The one miss under the full tracer (12 taps per build) was a hold of 567 ms. The 1 against 6 long holds is not shown to be a difference between the builds: the +unity29
row began right after a login with the test machine busier.

Twenty shortcuts and taps (not every one: see "Run and owed" below), with us and with ru, one picture each (`tests/shortcuts.py`,
`pictures/before-sc-*.png`, `after-sc-*.png`): the five lenses, Super+4, Super+S, Super+W, Super+D, Super+Tab, the
overlay on a long hold and Escape closing it, the quick Super+A and Super+4, the Alt tap and Alt+Tab look the same
before and after, except where the before shows the defect (Super+M in us typed "m" into the window; in the after
the music lens opens). Super+D types its letter in both (known from UNITY-20261225-004). Tab held with Super (key
repeat) ends on a different icon from run to run in both, by the number of repeats (15 to 25 in 1.2 s); in the ru
sheets it started LibreOffice Impress in the before run and left the Dash open in the after run, so the last two
pictures of those sheets (Alt+Tab) differ for that reason. In the ru before sheet Super+F also shows the defect (the
letter typed into the window); in the after sheet the files lens opens.

No count creeps: after the 200 presses an icon was taken out of the launcher, and at the next Super press its
number's key got its `XUngrabKey` and no `XGrabKey` (`raw/after-icon-read.txt`); the key then types into the window.
compiz's memory was read once, at the end (180 MB), not as a series.

smoke.sh equal before and after; stackcmp showed only the five unity packages differing while the test build was
on, and 0 of 59 after the way back to +unity28 (`raw/way-back.txt`).

Unit tests: the package build runs none (`-DENABLE_UNIT_TESTS=OFF`), and the order of two loops in `UnityScreen`
cannot be built by the unit harness without moving code; the proof is the rows above.

What "acted on" means in the traced rows: for the lens key, that the Dash's shortcut activation was entered with
the lens's letter; for the launcher key, that the launcher's key handler returned "handled". The traced rows have no
picture per press; the pictures are in the shortcut sheets.

The before main row ran in the session opened at 20:53 UTC on +unity28 from the repository (`raw/vrow-run1.txt`);
its own record has no login line. The first build of +unity29 failed at configure (the command lacked our nux
packages); the second, with them, is the gated one.

## Limits

- A key that enters the set is grabbed only at the next Super press, as before: after an icon is added or put back,
  or after a layout change moved a letter to another key, that one press can still miss when the key follows Super
  quickly. Seen before the change (the first press after the favourites were restored was not received at 0.3 s,
  `raw/before-icon-read.txt`); in the after run that press was received (`raw/after-icon-read.txt`), once.
  With Super held while the icon comes back, the key is not unity's until the next press, before and after
  (`raw/before-switcher-read.txt`, `after-switcher-read.txt`).
- A number whose icon was removed is released at the next Super press, as before, and Super with it then types the
  digit into the window. With one icon removed, six quick "Super, 4" presses opened the Dash 4 of 6 times before
  and 5 of 6 after (the digit does not cancel the tap; it is typed every time); a plain Super tap opened the Dash 5
  of 6 before and 4 of 6 after (`pictures/before-tap.png`, `after-tap.png`); those twelve had no key probe. The
  larger tap rows above explain such misses by the length of the hold.
- Measured in a virtual machine with a uinput keyboard; no real keyboard was used. The Launchpad reports describe
  the same on real ones.
- unity's own lock screen code (`OnScreenLocked`) does not run with our locker; not exercised.

## Run and owed

Against the rows of the approved design (the design text is not in this repository; the numbers are its own).
Rows said to be "on the published build" are in `gate/target-verification.txt`.

| Design row | State |
|---|---|
| 1. Main row, A and a launcher number, four gaps | run, before and after |
| 2. Grab and ungrab calls per Super press | run, before and after |
| 3. Set changes: an icon removed and put back; us, fr, us; the 33 layout rows | run; the 33 rows after only, against the +unity28 read of UNITY-20261225-004. An icon that was never in the launcher: added on the published build, its number worked at the first press; the grab of a new key was not shown by that run (the key was already bound) |
| 4. Shortcuts once with us and ru | run: the tap, Super+A/F/M/C/V, Super+4, Super+S/W/D, Super+Tab, the overlay and Escape, Tab held, the Alt tap, Alt+Tab (us and ru); Shift+4, keypad 4, Shift+keypad 4, Super+5 (us only, traced). Super+Space, Super+1, Super with 8 and 9 (no icon) and Alt+F2 in the rows below the table. Super+L in the lock row. Super+T after and the Shift and keypad variants with ru: on the published build (3 of 3, 9 of 9). Owed: Super with 2, 3, 6, 7 |
| 5. Lock and unlock, then the main row | run for Super+L (five presses around the lock, not the whole main row); the lock by idleness run on both; after it, on the published build, the main row with 4 presses per cell: 32 of 32 |
| 6. 200 presses; counts do not grow | run after (the before is the main row). compiz's memory on the published build over 200 presses: resident 182204 to 182312 kB in six readings |
| 7. smoke and stack comparison | run |
| 8. Unit test | none possible without moving code; not done by decision |
| 9. First Super press of a session | run, before and after, one press each |
| 10. Counts for the lens key and the launcher key | run, before and after |
| 11. After the 200 presses an icon removed: its key released | run after |
| 12. One activation per press | counted on the published build: one activation per press in 64 of 64 |
| 13. fr and us in the trace | run, before and after |
| 14. NumLock on, CapsLock on | run, before (twice; the quiet one is used) and after |
| 15. While locked, and the first press after the unlock | run, before and after |
| 16. One icon removed: the tap and the digit | run, 6 each before and after; the plain tap 180 more times each, and 12 under the tracer, with the full launcher (no icon removed) |
| 17. Super held while an icon comes back | run, before and after |
| 18. compiz restarted in the session | run after only, by restarting the session's unity7 service; `compiz --replace` itself on the published build: 16 of 16 |

Three rows of design row 4 run after the first list (`tests/owed3.py`, traced; `raw/b28-owed3-read.txt`,
`a29-owed3-read.txt`, 2026-12-26):

- Super+Space with the sources us and ru, the current source read after each press, then Super and A at 0.05 s.
  +unity29: 6 of 6 switches, the lens key received 6 of 6 (3 with ru active, 3 with us). +unity28: 5 of 6 switches
  (the switch right after compiz's restart did not take), the lens key received 5 of 6.
- Super with 1 at 0.05 s, 3 presses: +unity29 handled 3 of 3 (the first starts the application); +unity28 0 of 3
  received. The launcher of the test machine has four numbered icons, so 4 is its last number. Super with 8 and
  with 9, which have no icon: unity receives the key and the launcher does nothing, 3 of 3 each on both.
- Alt+F2: the command lens opens and Escape closes it. +unity28: `pictures/before-alt-f2.png`. +unity29:
  `pictures/after-alt-f2.png`, three times, from a repeat without the tracer (the picture of the traced row was
  taken while compiz was restarting, see "Seen by the way").

Also not run: a real keyboard, a stock Ubuntu system, a `show_launcher` binding changed at run time, two monitors,
a session open for days. "No count creeps" rests on one icon in one session.

## Seen by the way (not changed here)

- UNITY-20261225-009: Super+T, received by unity, starts the file manager only sometimes (2 of 6 with 8 s of
  waiting).
- UNITY-20261225-010: the launcher switcher's Super+Up and Super+Down actions are added on every Super+Tab session
  and never really removed, so their grab counts grow (read, not measured).
- UNITY-20261225-011: a finding in compiz from the reading, in its own task.
- UNITY-20261226-001: compiz ended with an abort and was restarted by the session once during these rows on each
  build (on the published +unity28 as well); in its own task.

## The build and the repository steps

Built from 8786fe5a (3c877dac and the changelog on 5941f528, the published +unity28), with our published nux +unity3
as extra packages, on 2026-12-25 21:33 to 21:53 UTC (`build/`). Ten binary packages, all names already published.
Database backup before the repository steps: `~/backups/UNITY-20261225-008-20261226T013625Z`, list sha256
`640fbda06c286e8075c034f320894560fe3f61f9b8bc03a4d404a1fe6c717842`. Snapshot `unity-resolute-20261225-008` on the
live `unity-resolute-20261225-004`: eleven records added, nothing removed or changed (`gate/snapshot-diff.txt`,
`gate/pool-check.txt`).
