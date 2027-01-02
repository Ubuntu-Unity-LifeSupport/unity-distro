# UNITY-20261223-011: a program can be pinned again by dragging it to the Launcher

Step 1, programs. Files onto the icons are step 2 and not in here. Published with unity +unity38, 2 January 2027, 13:59Z.

## What a person sees
A program dragged from the Dash, or a desktop file from the file manager, onto the Launcher: a gap opens between the icons, and the program is pinned there. In the published version the icon follows the pointer, nothing opens and nothing is pinned (`pictures/1-whole-movement.png` shows the new one).

- The pointer says yes only while the gap is open. Over the trash and the Ubuntu button it closes.
- Programs that run without being pinned stand below the pinned ones. So the gap opens above them (decided by the maintainer, 2 January 2027), also when the pointer is on them or in the empty space below (`pictures/2-pointer-in-the-empty-space.png`). A person who already has a pin below the running programs can drop beside it.
- An icon that is there already moves to the gap.
- A hidden Launcher comes out for a program (`pictures/5-hidden-launcher-comes-out.png`).
- Any other file, and two or more at once, change nothing in the Launcher.

**Which desktop files:** those in the applications directories, and those in one's own home that belong to the person, are marked as executable and cannot be changed by others. For a file of one's own: a double click on it in Nemo, "Mark as Trusted", then drag it. A pinned entry is started later without a question, so somebody has to have said yes once.

## Cause
The functions of the Launcher for a drag were emptied when Unity 7.7 came into Ubuntu (23.04). c4pp4 (gentoo-unity7) found the way back first; the lines are Unity's own of 7.6.0.

Launchpad bug [2064971](https://bugs.launchpad.net/ubuntu/+source/unity/+bug/2064971), "Can't drag icons to the dock from the launcher" (6 May 2024, Unity 7.7.0 on Ubuntu 24.10, status New), is most likely this fault; its text is one sentence. The newest unity in Ubuntu is 7.7.1+26.04.20260306-0ubuntu3, also in the series after 26.04, with the functions still empty (looked up 2 January 2027).

## Repair
`666d0579` (which files, the data of a drag) and `1323f4ec` (the drag), on +unity37. The first rows were run with the same patches on +unity36, `4924dd97` and `749951cb`. Different from 7.6:
- The gap is tied to the half of the icon the pointer is on. In 7.6 it changed sides at every pixel, and the drop could land on the other side of what was shown.
- `ReorderBefore` of the model can leave the gap on the wrong side when the numbers of two icons follow each other; it is put right afterwards. The model is as it was.
- The gap waits 0.5 s for a drop that comes after nux has noticed the released button.
- The data of a drag are copied, and may be missing. The old code went on with an old string then.
- After an accepted drop nux keeps a reference to the Launcher. It is let go when the shell is taken down. Without this the next reload of the shell showed no pinned program at all, and the next save would have lost them (`rows/reloads-before-the-repair.txt`).
- A monitor may go during a drag, with its Launcher; 7.6 called the missing one.
- The data of a drag that was never announced are forgotten when it leaves the Launcher.
- For a file it does not take, the Launcher now tells the source "no"; in the published version it says nothing.

Tried and taken back: starting programs at the place the saved list gives them. After the ordinary "Lock to Launcher" they came up above the icon just pinned.

## Tests
Launcher 60, which files 14, controller 91, all passed. `DragAndDrop_SingleLauncher` of the controller is left out: it aborts in its own set-up, on the published code too. The package build runs only those that need no display, of the new ones `test-pinnable-path`.

With the checks for a missing monitor taken out, `DragAndDrop_MonitorGoesDuringTheDrag` aborts. Two monitors are shown by unit tests only, there is no second one here. Nux' reference to the Launcher has no unit test, the reload rows show it.

## Rows on target-desktop-2, 2 January 2027
First with the shell plugin from the test root in the place of the package's (the table, "with the change"); all of it again with the packages of the release, see below.

| row | published +unity36 | with the change |
|---|---|---|
| XTerm from the Dash to 13 places | nothing pinned, no gap (one place, 1 January) | 13 of 13 as wanted (`rows/places.txt`) |
| the same with two running programs, 5 places | | 5 of 5 |
| log out, log in, the running programs started by hand | | the pin stays above them, starts at a click |
| Firefox (a snap): drop, log in, click | | there, starts |
| own file marked as executable, also with a space and Cyrillic letters | nothing pinned | pinned, there after a login |
| not marked; a text file; two files at once | nothing | nothing |
| a text file across the Launcher into an editor | | opens there |
| twenty quick drops | | 20 of 20 |
| hidden Launcher, the pointer at the very edge | does not come out | comes out, pinned; not for a text file |
| Launcher at the bottom; scale 2, folded | | 4 of 4; 3 of 3 |
| double click in the Dash right after a drop or a refusal | | clean, 6 of 6 |
| shell loaded again after a drop, icons and setting counted | 5 icons (drag refused) | the same number as before, each time |
| shell loaded again while the drag stands | | 5 icons, nothing pinned |
| lock and unlock, log out and in after drops | | 8 icons, 8 in the setting |

Details: `rows/others.txt`. Crash files of compiz from between two series before 08:40 UTC of 2 January were not kept; the log of apport has none that is not known. No new crash file with the final code. The first trial plugin ended once by an abort, see UNITY-20270102-001.

### With the packages of +unity38
Built from `10324c35`, nux +unity4 from the server; 10:39 to 11:31 UTC, `rows/release-build.txt`.
- Installed over +unity37 with the old nux: apt brought the new nux along. Smoke list before and after: the same.
- 18 places of 18, with and without running programs; files; twenty quick drops, 20 pinned; two files; Escape; launcher at the bottom; hidden launcher; a text file across into an editor; second drag after 0.3 s and 1.2 s, 3 of 3; Qt 5 and Qt 6; 600 files at once refused; scale 2.
- Double click on a program right after a drop or a refusal: one start, nothing below pressed, 6 of 6.
- Firefox, XTerm and two files pinned by dragging: 8 icons and 8 entries after reloads of the shell, after a lock and after a new login, in the same order; Firefox opens at one click.
- Orca running: two programs pinned by dragging, ten times, 20 of 20; a program with a tray icon comes and goes; the shell and the panel's service go on (`rows/release-build-reader-and-reload.txt`).
- A file held over the Launcher while the shell is loaded again (2 reloads counted): nothing pinned, the list unchanged, all icons there.
- Back to +unity37, with the new nux and with the old one, and forward again: the desktop starts each time.
- Double click on the Dash's close button over a maximized window: in turns with +unity37, both with the new nux, the window was kept 24 of 24 and 24 of 24. Three cases: as the Dash opens, after a click into its search field, after a drag onto the Launcher. Gaps of 99 to 352 ms by the X server's own times (`rows/close-button-turns.txt`). In an earlier run with +unity38 and a gap of 0.20 s asked for, the window was closed once; the real gap was not measured then. In the row before it a second click had come after 452 ms instead of 100, and after more than 400 ms it counts as a click of its own.
- No new crash file.

## It needs nux +unity4
With the nux before, a drag from a Qt program over the Launcher can count as the program that was dropped there last, a text file too (UNITY-20270102-010). So the package `unity` depends on that version (`ed5a9395`). apt brings it along when only unity is installed, and refuses to take nux back alone.

## Limits
- In the check of the live version one first drop after a new login, out of the Dash, did not pin; the next seven did. Being looked into.
- Escape does not end a drag out of the Dash, it empties the search. Let go over the trash or beside the Launcher. From Nemo Escape works.
- A second drag out of the Dash that begins within about 0.2 s after a drop is lost (UNITY-20270102-004).
- No place between two running programs that are not pinned.
- With no unpinned program running, a drop after the last pin is saved behind the entry for running programs. After a reload of the shell, programs running by then stand above that pin.
- A second drag begun within 0.2 s of the first can be taken for the first one (by reading).
- If the saved list changes while the pointer stands still over the gap, the pin can land at an end (by reading).
- A pin is not checked again after the drop. An unpacked archive can bring the executable mark along, as in the file manager.
- The check of the mode does not see access lists, other members of the private group, or who may write to the directory.
- Files below a directory `snap`, and names with a percent sign, are refused: they would be lost at the next login.
- A source that gives no data at the start can hold the shell for up to 2.5 s at the entry onto the Launcher.
- Disk icons cannot be dragged there; nothing was found that sends such a drag.

Not tested: two monitors, Flatpak, a lock during a drag, real hardware.

## Publication
Published on 2 January 2027, 13:59Z. Live check: `gate/target-verification.txt`. Database backup before the repository steps: `UNITY-20261223-011-20270102T133333Z`. Snapshot unity-resolute-20270102-u38 on the live unity-resolute-20270102-n04; the difference is unity +unity38 with its packages and source. No new binary names. After the update a person has to log out and in again.
