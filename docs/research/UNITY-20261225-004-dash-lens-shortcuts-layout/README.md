# UNITY-20261225-004: the Dash's lens shortcuts did nothing with a non-Latin layout

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity28 (on the published +unity27). Found by the layout measuring of
UNITY-20261223-014 (row 8). Test machine: VirtualBox, the fully published stack, 2026-12-25. Raw output: `raw/`;
scripts: `tests/`; pictures: `pictures/`; the unit test's records: `unit/`.

## What the user saw

With a Russian (or Greek) layout active, Super+A (applications), Super+F (files), Super+M (music), Super+C (photos)
and Super+V (video) opened nothing, and the letter was typed into the focused window. Super tap, Super+number,
Super+T and the other shortcuts worked. Launchpad #1280759 (2014, Triaged, High, a duplicate of #1226962; no patch)
is this report.

## Cause

- The lens letters are Latin and not translated: the installed scope files declare `Shortcut=a`, `f`, `m`, `c`, `v`
  and no localized one (`raw/scope-shortcuts.txt`).
- While Super is held, the plugin takes the pressed key's symbol in the first layout group
  (`plugins/unityshell/src/unityshell.cpp`, KeyPress), and the session keeps the active layout first: the X layout
  list is the active layout followed by `us` (`raw/keycodes-by-layout-list.txt`). With Russian active the key A
  gives Cyrillic ef.
- The launcher turns the symbol back into a key code and compares key codes (`HandleLauncherKeyEvent`), so its
  shortcuts work in every layout; it was changed to do so for this very case in 2014 (LP #1294885). The Dash
  compared the symbol's name ("Cyrillic_ef") with the lens's letter ("a") and found nothing.
- compiz grabs every key with Super; a key that nobody handles is passed on to the focused window: the typed letter.
- Stock Ubuntu Unity 26.04 has the same lines in these files (`raw/stock-compare.txt`); by reading, the same
  behaviour. Not run on a stock machine.

Not fixed elsewhere: nothing in Unity's history after 2014, in the gitlab mirror's branches, the Gentoo overlay
c4pp4/gentoo-unity7, AUR's unity or UnityX (looked on 2026-12-25; GitLab issue comments were not read).

## The change (commit 12e9b7c)

The present comparison by the symbol's name stays first and unchanged. Only if it finds no lens, the lens whose
letter has the pressed key's code is opened (`impl::ShortcutForKeycode`, a pure helper: the lens letters, the pressed
key code, and a function that gives a letter's key code; ASCII letters only, key code 0 never matches).

The rule that results: the key of the letter in the active layout; if the active layout has no such letter, the key
at its US position. One key per letter. Nothing changes for a layout that has the letter.

## Before and after: 33 rows (`raw/lens2-f1-before-unity27-read.txt`, `raw/lens2-g1-after-unity28-read.txt`)

The scripts' own output, with the X layout list of each row: `raw/lens2-f1-before-unity27.txt`,
`raw/lens2-g1-after-unity28.txt`. The installation on the test machine: `raw/install-unity28.txt`.

One press per row with Super held, on a uinput keyboard, by key position; from a screenshot of each: did the Dash
open, which lens (the lens bar and the search field's hint, compared with the us rows of the same letter), and did
the desktop's type-ahead box appear (the letter went to the desktop).

| User's sources (active one) | Keys pressed (US positions) | +unity27 | +unity28 |
|---|---|---|---|
| us | A F M C V | each its own lens | the same |
| us+ru (ru) | A F M C V | nothing, letter typed (5 of 5) | applications, files, music, photos, video |
| ru+us (ru); ru alone | A F M | nothing, letter typed | applications, files, music |
| us+ru (us) | A M | applications, music | the same |
| fr; fr+us (fr); fr+ru (fr) | Q (azerty's A), semicolon (azerty's M), F | applications, music, files | the same |
| fr; fr+us (fr); fr+ru (fr) | A (azerty's Q), M (azerty's comma) | nothing, letter typed | the same: nothing, letter typed |
| fr+ru (ru) | A | nothing, letter typed | applications |
| fr+ru (ru) | Q | nothing, letter typed | the same (no lens has that key) |
| de | A M | applications, music | the same |
| gr (Greek) | A F | nothing, letter typed | applications, files |

Pictures of two Russian rows before and after: `pictures/lens-ru-before-after.png`. An earlier, coarser run that
only saw "the Dash opened": `raw/lens-e1-unity27.txt`, `raw/lens-e1-unity27-measured.txt`.

## Other rows on +unity28 (`raw/extra-x1-after-unity28.txt`, `raw/extra-x1-read.txt`, `pictures/`)

- The shortcut overlay (Super held) shows the lens letters as Latin letters with us and with ru active
  (`pictures/overlay-us-ru-unity28.png`). With ru active it names two window shortcuts with Cyrillic letters
  (Super+Ц for the spread); that text comes from elsewhere and was not looked at before the change.
- Super+T opens the trash and Super+1 the first launcher icon, with us and with ru. The script's "Super+4: none"
  lines are a fault of the script: the settings window it opens was already open or came later than the read (it
  is in the following pictures).
- With the Dash open, Super+F switches to the files lens, with us and with ru (`pictures/extra-x1-sheet.png`, top row).
- A Super+letter that is no shortcut (Super+D) still types its letter into the focused window, in both layouts
  (same sheet, middle row; with ru the focused window was the settings window left open).
- Lock: Super+L and Ctrl+Alt+L lock with us and with ru and the password unlocks; one lock by idleness (idle delay
  20 s for the test) locked after 15 s; after the unlock the session was still unlocked 45 s later
  (`raw/lock-rows-unity28.txt`; the first password there was typed by the script before the lock screen took it,
  the second unlocked).
- Smoke check before the upgrade and on +unity28: equal (`raw/smoke-before.txt`, `raw/smoke-after-unity28.txt`).
  Stack comparison on +unity28: the five unity packages differ; after the way back to +unity27 from the repository
  and a new login: 0 of 59 differ (`raw/stackcmp-on-unity28.txt`, `raw/back-to-unity27.txt`).

## Unit test (`unit/`)

The package build does not build or run unit tests (`debian/rules` sets `-DENABLE_UNIT_TESTS=OFF`). The new case
`TestUnityshellPrivate.TestShortcutForKeycode` was built and run in a chroot with the package's build dependencies
(`unit/run.sh` and the files beside it): 17 of 17 tests of `test-unityshell-private` pass (`unit/unit-test-run.txt`).
Three one-line faults put into the helper each make the new case fail, and the unchanged helper passes again
(`unit/mutants.txt`): key code 0 allowed to match; non-ASCII letters looked up; the comparison inverted.
The call in `unityshell.cpp` itself is covered by the 33 rows, not by a unit test.

Which of our packages run tests at build at all was scanned from the committed build logs for docs/TESTING.md:
`raw/build-tests-scan.txt`.

## Limits

- The key at the US position is used whenever the active layout lacks the letter, whatever other Latin layout the
  user has configured: the session's X layout list holds only the active layout and `us`.
- Xlib's order when a letter is on two keys was not read in source; it is shown for the lens letters by
  `raw/keycodes-by-layout-list.txt`, and the fix does not depend on it for a layout that has the letter.
- Not tested: real hardware; layouts other than us, ru, fr, de, gr; the keypad; input methods.
- The new unity takes effect at the next login (compiz loads the plugin when the session starts).

## The build

Built from 5941f52 (12e9b7c and the changelog on 30e6645e, the published +unity27), with our published nux +unity3
as extra packages, as +unity27 was. Ten binary packages, all names already published.
