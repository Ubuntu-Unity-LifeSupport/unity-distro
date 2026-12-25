# UNITY-20261225-008: a key pressed right after Super was sometimes typed into the window

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity29 (on the published +unity28). Found by the live check of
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
  the key's own code four of each (one per ignored-modifier combination). Every traced miss has the key inside the
  time between its ungrab and its re-grab; the hits at the same gap had that time elsewhere (`raw/t8-l1-gaps.txt`).
- On the first Super press of a session nothing is removed yet: 0 ungrab calls for the key, and the key at 81 ms was
  received (`raw/before-first-read.txt`, one press).
- The functions involved are the same text as in Ubuntu's unity 7.7.1+26.04.20260306-0ubuntu3 and compiz
  1:0.9.14.2+25.10.20250930-0ubuntu3 (`raw/stock-compare.txt`); by reading, stock behaves the same. Not run on a
  stock machine. The call from the Super press dates from 2011 (lp:unity rev 1520).

## The change

`EnsureSuperKeybindings()` now creates the new actions first and removes the old ones afterwards
(`plugins/unityshell/src/unityshell.cpp`, commit `3c877dac`, +6 -3 lines). compiz counts its key grabs: adding an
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
| Lock (Super+L) and unlock | no grab calls and no keys while locked; shortcuts work after | the same; first press after the unlock received |
| compiz restarted in the session | not run | 16 of 16 received and acted on |
| Launcher switcher: Tab tapped 1, 2, 4 times with Super held | first icon, Writer, Impress selected; Escape cancels | the same |

Files: `raw/after-row1-read.txt`, `after-first-read.txt`, `after-many-read.txt`, `beforeq-caps-read.txt`,
`beforeq-num-read.txt`, `after-caps-read.txt`, `after-num-read.txt`, `before-layout-read.txt`,
`after-layout-read.txt`, `before-lock-read.txt`, `after-lock-read.txt`, `after-restart-read.txt`,
`before-switcher-read.txt`, `after-switcher-read.txt`; the whole after run with the install and both smoke checks:
`raw/install-after-run.txt`. (The first CapsLock, NumLock and lock rows of the before were taken while a build ran
on the builder, `raw/before-caps-read.txt` and `before-num-read.txt`; the table uses the repeat on a quiet builder.)

Every Super shortcut and the taps, with us and with ru, one picture each (`tests/shortcuts.py`,
`pictures/before-sc-*.png`, `after-sc-*.png`): the five lenses, Super+4, Super+S, Super+W, Super+D, Super+Tab, the
overlay on a long hold and Escape closing it, the quick Super+A and Super+4, the Alt tap and Alt+Tab look the same
before and after, except where the before shows the defect (Super+M in us typed "m" into the window; in the after
the music lens opens). Super+D types its letter in both (known from UNITY-20261225-004). Tab held with Super (key
repeat) ends on a different icon from run to run in both, by the number of repeats (16 to 23 in 1.2 s).

No count creeps: after the 200 presses an icon was taken out of the launcher, and at the next Super press its
number's key got its `XUngrabKey` and no `XGrabKey` (`raw/after-icon-read.txt`); the key then types into the window.
compiz's memory was read once, at the end (180 MB), not as a series.

smoke.sh equal before and after; stackcmp showed only the five unity packages differing while the test build was
on, and 0 of 59 after the way back to +unity28 (`raw/way-back.txt`).

Unit tests: the package build runs none (`-DENABLE_UNIT_TESTS=OFF`), and the order of two loops in `UnityScreen`
cannot be built by the unit harness without moving code; the proof is the rows above.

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
  of 6 before and 4 of 6 after (`pictures/before-tap.png`, `after-tap.png`). The tap not always opening the Dash is
  there on both versions and is not looked into here.
- Measured in a virtual machine with a uinput keyboard; no real keyboard was used. The Launchpad reports describe
  the same on real ones.
- unity's own lock screen code (`OnScreenLocked`) does not run with our locker; not exercised.

## Seen by the way (not changed here)

- UNITY-20261225-009: Super+T, received by unity, starts the file manager only sometimes (2 of 6 with 8 s of
  waiting).
- UNITY-20261225-010: the launcher switcher's Super+Up and Super+Down actions are added on every Super+Tab session
  and never really removed, so their grab counts grow (read, not measured).
- UNITY-20261225-011: compiz's `removePassiveKeyGrab` steps past the end of its list when it erases the last entry
  (read).
