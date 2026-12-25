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

## Before and after: 33 rows (`raw/lens2-f1-before-unity27-read.txt`, `raw/lens2-g2-after-unity28-read.txt`)

The after rows were run twice on +unity28, in two sessions; the two reads are equal in all 33 rows
(`raw/lens2-g1-after-unity28-read.txt`, `raw/lens2-g2-after-unity28-read.txt`). The scripts' own output with the X
layout list of each row: `raw/lens2-f1-before-unity27.txt` and `raw/lens2-g2-after-unity28.txt`; of the first after
run only the last lines were kept (`raw/lens2-g1-after-unity28.txt`), which is why it was repeated. The installations:
`raw/install-unity28.txt`, `raw/install-unity28-second.txt`. The pictures themselves (33 and a reference per run)
are not in the repository; their sha256 values are in `raw/pictures-sha256.txt`.

How the lens is told: each picture's lens bar and search hint region is compared with the five us pictures of the
same run; the nearest is taken if it is closer than 0.02 (a match is 0.017 or less, another lens 0.067 or more).
Against the us pictures of the before run the distances are larger, because the Dash's background differs between
sessions, and the threshold fails; the nearest lens is still the same in every row
(`raw/lens2-g2-after-unity28-read-against-before-us.txt`).

One press per row with Super held, on a uinput keyboard, by key position; from a screenshot of each: did the Dash
open, which lens (the lens bar and the search field's hint, compared with the us rows of the same letter), and did
the desktop's type-ahead box appear (the letter went to the desktop).

| User's sources (active one) | Keys pressed (US positions) | +unity27 | +unity28 |
|---|---|---|---|
| us | A F M C V | each its own lens | the same |
| us+ru (ru) | A F M C V | nothing, letter typed (5 of 5) | applications, files, music, photos, video |
| ru+us (ru); ru alone | A F M | nothing, letter typed | applications, files, music |
| us+ru (us) | A M | applications, music | the same |
| fr | Q (azerty's A), semicolon (azerty's M), F | applications, music, files | the same |
| fr | A (azerty's Q), M (azerty's comma) | nothing, letter typed | the same: nothing, letter typed |
| fr+us (fr); fr+ru (fr) | Q (azerty's A) | applications | the same |
| fr+us (fr); fr+ru (fr) | A (azerty's Q) | nothing, letter typed | the same: nothing, letter typed |
| fr+ru (ru) | A | nothing, letter typed | applications |
| fr+ru (ru) | Q | nothing, letter typed | the same (no lens has that key) |
| de | A M | applications, music | the same |
| gr (Greek) | A F | nothing, letter typed | applications, files |

Pictures of two Russian rows before and after: `pictures/lens-ru-before-after.png`. An earlier, coarser run that
only saw "the Dash opened": `raw/lens-e1-unity27.txt`, `raw/lens-e1-unity27-measured.txt`.

## Other rows on +unity28 (`raw/extra-x1-after-unity28.txt`, `raw/extra-x1-read.txt`, `pictures/`)

- The shortcut overlay (Super held) shows the lens letters as Latin letters with us and with ru active
  (`pictures/overlay-us-ru-unity28.png`). Seen by the way: with ru active it names two window shortcuts with
  Cyrillic letters (Super+Ц for the spread). That is the label of the right physical key in the active layout; it
  only sits oddly beside the lens letters shown as Latin. Not from this change.
- Super+T opens the trash and Super+1 the first launcher icon, with us and with ru. The script's "Super+4: none"
  lines are a fault of the script: the settings window it opens was already open or came later than the read (it
  is in the following pictures).
- With the Dash open, Super+F switches to the files lens, with us and with ru (`pictures/extra-x1-sheet.png`, top
  row). The numbers of `raw/extra-x1-read.txt` (made by `tests/extra-read.sh`) show it for us only; for ru the
  settings window behind the Dash changes the region, and the row rests on the picture.
- A Super+letter that is no shortcut (Super+D) still types its letter into the focused window, in both layouts
  (same sheet, middle row; with ru the focused window was the settings window left open).
- Lock: Super+L and Ctrl+Alt+L lock with us and with ru and the password unlocks (`raw/lock-rows-unity28.txt`,
  made by `tests/win.py`). One lock by idleness with its own script (`tests/idle.sh`, `raw/idle-lock-i1-unity28.txt`):
  a key at a known moment, idle delay 20 s for the test: locked 21 s after the key (LockedHint first, the switch to
  the lock screen's VT within 2 s), the password unlocked, and the session was still unlocked 45 s later. A first,
  hand-made idle row is at the end of `raw/lock-rows-unity28.txt`: there the delay was set some seconds after the
  last key (hence "after 15 s"), and the first password was typed before the lock screen took it.
- Smoke check before the upgrade and on +unity28: equal (`raw/smoke-before.txt`, `raw/smoke-after-unity28.txt`).
  Stack comparison on +unity28: the five unity packages differ; after the way back to +unity27 from the repository
  and a new login: 0 of 59 differ (`raw/stackcmp-on-unity28.txt`; `raw/back-to-unity27.txt` has apt's lines of the
  second way back).

## Unit test (`unit/`)

The package build does not build or run unit tests (`debian/rules` sets `-DENABLE_UNIT_TESTS=OFF`). The new case
`TestUnityshellPrivate.TestShortcutForKeycode` was built and run in a chroot with the package's build dependencies
(`unit/run.sh` and the files beside it): 17 of 17 tests of `test-unityshell-private` pass (`unit/unit-test-run.txt`).
Three one-line faults put into the helper each make the new case fail, and the unchanged helper passes again
(`unit/mutants.txt`): key code 0 allowed to match; non-ASCII letters looked up; the comparison inverted. The test
would not notice a helper that returned the last matching letter instead of the first; lens letters are distinct.
The call in `unityshell.cpp` itself is covered by the 33 rows, not by a unit test.

Which of our packages run tests at build at all was scanned from the committed build logs for docs/TESTING.md:
`raw/build-tests-scan.txt`.

## Known limit, found by the live check: the first press after a switch sometimes misses (UNITY-20261225-008)

After the release, on the published +unity28 from the repository (`raw/live-install.txt`: the five fetched files have
the tested build's sha256; new login), the 33 rows were run again: 31 as in the two after runs, and 2 missed
(`raw/lens2-v1-live-unity28-read.txt`): "us+ru, ru active, key A" and "ru+us, ru active, key A", each the first key
press after the layout had been changed. The following keys in the same layout opened their lenses.

A series for it (`tests/afterswitch.py`, `raw/afterswitch-s1-live-unity28.txt`, `raw/afterswitch-s1-read.txt`): switch
to ru, then Super+A after 0.3, 0.6, 1, 2 and 4 s, three times each.
- Switch with Super+Space: 13 of 15 opened; the misses were at 0.3 s and at 2.0 s, the Cyrillic letter went to the
  desktop (`pictures/afterswitch-misses.png`). Not bound to the delay.
- Switch by rewriting the list of sources: 15 of 15.
- A second series (`tests/afterswitch2.py`, `raw/afterswitch2-s2-live-unity28.txt`, `raw/afterswitch2-s2-read.txt`):
  switch with Super+Space, Super+A 1 s later, twelve times in each direction: 12 of 12 after a switch to ru and
  12 of 12 after a switch to us. The miss did not show in it.
- All rows together: 4 misses in about 57 first presses after a switch to ru; none on a later press in the same
  layout. The two after runs before the release had none in 8 such presses.
- Super+T after a switch is not measured yet. The first series' lines ("1 of 3" in every row) are void: the trash
  window it opened stayed open. The second series closed the window each time and counted 4 of 12 in each
  direction, but in a fixed pattern (opened, not, not, opened, ...) through both directions, which points at the
  script's handling of the file manager's window and not at lost key presses; these lines say nothing either way.

The cause is not established. Ruled out as the simple explanation: a plain X client that asks Xlib for the key code
of "a" every 20 ms through twenty switches always gets 38, whether or not it refreshes the mapping
(`tests/kcwatch.py`, `raw/kcwatch-three-modes.txt`). Whether the launcher's shortcuts and the lens shortcuts in a
Latin layout miss in the same way after a switch is not known: the lens shortcut after a switch to us opened 12 of
12, and there is no valid launcher row. UNITY-20261225-008 takes this on.
Before +unity28 every such press failed, so nothing is worse than it was.

### Correction, 25 December, later: what that limit was (UNITY-20261225-008)

The limit named at the +unity28 release was an old defect seen through one case. It is not bound to a layout switch
and not to the change of this card: a key pressed shortly after Super sometimes goes to the focused window instead of
the Dash or the launcher, in any layout.

- Without a layout switch, us layout, 32 presses per row (Super, then A after 0.02, 0.05, 0.15 and 0.3 s, read from
  screenshots): missed 7 of 32 on +unity25, 10 of 32 on +unity27, and 12 of 32 and 3 of 32 in two sessions on
  +unity28.
- Measured by the kernel's event times: with 81 to 84 ms between Super and the key, the lens key A reached unity
  1 time in 8 and the launcher key T 2 times in 8; with 331 ms and more, 16 of 16.
- On every press of Super, unity removes all its Super+key bindings and adds them again; a key that arrives while
  its binding is away is not unity's. Every traced miss had the key inside that window. The functions involved are
  the same text as in Ubuntu's unity 7.7.1+26.04.20260306-0ubuntu3 and compiz 1:0.9.14.2+25.10.20250930-0ubuntu3.
- Reported for Unity since 2012: LP #994161 ("Unity Super+[1-9] shortcuts to switch apps don't work consistently
  when pressed quickly", Confirmed, no patch) and LP #1105249 (2013).
- The four misses counted above were presses about 0.3 s after Super, where a miss is rare; that all four followed
  a layout switch is not explained and is not claimed as a link any more.

The work continues in UNITY-20261225-008.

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
