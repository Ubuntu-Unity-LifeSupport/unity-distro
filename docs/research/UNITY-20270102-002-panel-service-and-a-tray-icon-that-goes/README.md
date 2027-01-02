# UNITY-20270102-002: the panel's service crashes after a program with a tray icon has closed, when a screen reader is used

Published with unity +unity38, 2 January 2027, 13:59Z (gate and live check: `research/UNITY-20261223-011-pin-by-dragging/`).

## What a person meets
A screen reader, or any other program that reads what is on the screen through the accessibility interface, is in use. A program with an icon in the panel (an application indicator) is closed. When the next reader starts, `unity-panel-service` crashes. systemd starts it again, and the icons and menus of the panel come back. Without a reader it does not happen.

Found on 2 January 2027 on a test machine, as a side effect of a script that reads the accessibility tree.

## Cause
Each entry of the panel has an accessible object, made by the service. It points to the entry and holds its menu. Once a reader has asked for the menu, the accessible object of the menu holds ours as its parent. So ours stays when the indicator removes the entry and frees it, and points to freed memory. When another reader comes, atk-bridge walks over all its objects, and `panel_indicator_entry_accessible_ref_child` (`services/panel-indicator-entry-accessible.c:296`) takes the menu from there.

Read from two crash files, the first one and one of the rows below: both stop at the same instruction, the object and the menu are alive, the list of the indicator no longer has the object, and the memory of the entry has other contents.

## Is it known or repaired
- Launchpad bug 1063212 (2012, Ubuntu 12.10) is the same by its stack: the same function and line, the same walk of atk-bridge. Open for unity. Its page does not say what the people were doing.
- Launchpad bug 1665363 (2017): the same function and line, reached when a menu is opened. Open. Not shown to be the same.
- Bugs 817477 and 913324 are other faults in the same file, repaired in 2011 and 2012.
- The file has not been changed in the later Ubuntu versions of unity 7 that we have, but for one test of the pointer in 2016, which a freed entry passes.

## Repair
`5aded16b` (in the rows still `b8284a0d`, the same patch), on +unity37: when the entry is removed, its accessible object forgets the entry, lets go of the menu, is taken out of the menu's accessible object as its parent, and says "defunct" to the readers. All else in the file already knew what to do without an entry.

Nothing is done for an indicator that goes as a whole: its accessible object holds it, and is itself held by those of its entries, so it cannot go while the service runs. The service removes indicators only when it ends.

The service of the lock screen is the same program, so it has the same repair. This is by reading.

## Tests
Two new ones in `test-panel-service`: an entry removed after its menu was read, while the menu itself stays, and the other entries stay as they are. 31 pass. Without the repair the first one fails.

## Rows on target-desktop-2, 2 January 2027
One round: a small program with a tray icon and a menu starts (`rows/tray.py`), a reader reads the panel (`rows/reader.py`), the program ends, a reader comes again (`rows/trayrow.sh`).

| | crashes | the reader reaches, icon there / gone |
|---|---|---|
| published +unity36, 12 rounds | several, the first by round 4 | 80 objects, 8 menus / not read |
| published +unity36, 12 rounds without a reader | 0 | |
| our build without the repair, 12 rounds | 5 | 80, 8 / 75, 7 |
| our build with a first form of the repair, 12 rounds, twice | 0 | 80, 8 / 75, 7 each time |
| our build of `6c7f7be9`, the form before the last on the package +unity37, 12 rounds, twice | 0 | 80, 8 / 75, 7 each time |
| our build of `b8284a0d` on the package +unity37, 12 rounds | 0 | 80, 8 / 75, 7 each time |
| the package +unity38, 28 rounds (4 of them with Orca running) | 0 | 80, 8 / 75, 7 each time |

The first two builds come from the same test root and differ in the one call (`rows/series.txt`). The first form did not take the object out of the menu's; two objects for each icon stayed then, now one (`rows/series2.txt`, `rows/series3.txt`). The last form does this only for a menu that was read, so there is no extra work where nobody uses a reader.

Menus of windows with the repair, all forms and the package +unity38, 8 rounds with Orca running: Pluma 316 objects and 22 menus, the calculator 99 and 11, the same as with +unity36.

## Limits
- The objects that the service gives to a new reader still grow by one menu for each icon that goes. That menu is never destroyed by the package `indicator-application` 12.10.1 (`src/indicator-application.c`, lines 555 to 609), with or without a reader. It costs about 10 kB each time: 36972 kB before, 37204 kB after 22 icons.
- Not run on the lock screen, and nobody has listened to the screen reader's speech.
