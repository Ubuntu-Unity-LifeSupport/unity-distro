# UNITY-20270101-005: a program pinned from a desktop file of one's own is gone after the next login

Released in unity 7.7.1+26.04.20260306-0ubuntu3+unity36 on 2 January 2027 (UNITY-20270101-006, source `99a27a17`; the change is `eb9f39c8`). +unity35, which the rows below name, was built and tested but not published.

## What a person sees
A program started from a desktop file on the desktop or in `/opt` and pinned to the Launcher is gone from the Launcher after the next login. One from `~/.local/share/applications` stays.

## Cause
Commit `9f257231` (19 November 2025, "fix snap applications not sticking to launcher after update") gave `launcher/ApplicationLauncherIcon.cpp` a function `NormalizeDesktopId()` that cuts EVERY path to its file name. The icon
is then stored as `application://x.desktop`; the name is not found in the data directories at the next login. The sister function for the favourites, `NormalizeDesktopIdFromPath()` in `launcher/FavoriteStorePrivate.cpp`, cuts
only paths with `/snap/`.

Not fixed elsewhere: `ubuntu/devel` of the team's repository (head `6f01ccb`, 21 April 2026) has the same function, and 7.7.1+26.04.20260306-0ubuntu3 is the newest version in Ubuntu (looked up on 1 January 2027). One search of
the bugs of `unity` on Launchpad for "launcher desktop file pinned": no report of this then. Reported on 2 January 2027 as
[LP #2194897](https://bugs.launchpad.net/ubuntu/+source/unity/+bug/2194897), after the steps had been walked on the live system of the released image, without any package of ours: the icon is gone after the next login there too.

## Repair
`eb9f39c8` on `f7b19de0`: the function is removed, the icon uses the one of the favourites. Only a path that contains `/snap/` is cut. `Application::desktop_id()` gives the plain name for everything in the data directories, so
ordinary programs do not change.

A program pinned from `~/snap/...` or another directory named `snap` is therefore still lost, as before.

Two things that change with the address, as they were before `9f257231` (read, not tested):
- A desktop file outside the data directories that has the name of an installed program stays itself; before, the next login showed the installed program.
- A count or progress bar that a program announces under `application://x.desktop` is not shown on an icon whose address is a whole path.

Pins already stored without a path stay lost: the path is not kept anywhere. They have to be pinned once more; the changelog says so.

Not taken: the overflow of the sort priority in `LauncherModel.cpp`. The numbers start at some thousands and grow by 1 or 2 with each reordering; only tests use the largest `int`.

## Tests
- Two tests still expected that an icon without a desktop file is unpinned; `d310b03a` had changed that on purpose. They are one test now, with the new expectation. New: a Snap's path changes from revision 12 to 13, the address
  and the pin stay.
- The repair itself is covered by the existing `UpdateDesktopFileRemoteUri`, which failed before. The Snap test guards the rule and would pass on the old code too.
- Run by hand with a display, plain build of `eb9f39c8` (`rows/x-tests.txt`): 82, 21, 90, 21 and 7 tests, all pass.

## Rows on target
- `rows/u34-pin.txt`, 1 January 2027, pinned 21:10, next login 21:11 UTC, published +unity34, one run. Three files, started with `gio launch` from a script, not by a double click; pinned with the mouse from the icon's menu. After the next login the
  ones from the desktop folder and `/opt` are not in the Launcher (`u34-after-login.png`), the one from `~/.local/share/applications` is.
- `rows/u35-pin.txt`, the release's package +unity35, one run, started and pinned the same way, with Firefox (a Snap) as the fourth. Stored: `application:///home/mike/Рабочий стол/p5-desk.desktop`,
  `application:///opt/p5/p5-opt.desktop`, `application://p5-own.desktop`, `application://firefox_firefox.desktop`. All four are in the Launcher after the next login (`u35-after-login.png`); a click on the first two starts them.
- A real update of the Snap in the running session (149.0.2-1, revision 8107, to 162.0.1-1, revision 9372): Firefox stays pinned, at once and after one more login. The old version was read from
  `snap list` before the update and is not in the row file. Which desktop file Firefox was matched with was not looked at, so the cut of a `/snap/` path is shown by the unit test only.
- The list of target had eight programs before (`target-list-before.txt`). Four of them have no icon in the Launcher and go at the first save, with +unity34 too. The other four keep their address and their order.
- The file is deleted in the running session: the icon goes from the Launcher (pictures). For a file outside the data directories its address stays in the setting until the next save of the list, because
  `RemoveFavorite()` does not accept the path of a file that is gone (`rows/u35-delete-one.txt`, 4 of 4); the next save drops it, and no icon is shown for it
  (`u35-two-deleted.png`). This is new against +unity34, where the short address was removed at once (read, not run). If the file comes back before the next save, so does the icon at the next login.
- With the package +unity36, on the second test machine, by agent B on 2 January 2027, one run, done as a person does it: double click on the desktop, "Lock to Launcher", log out, log in. The address keeps its path, both pins are
  on the Launcher, a click starts the program (`rows/package/pinned-file.txt` in the card of UNITY-20270101-006).
- `/var/crash` held only files from before these rows; the newest is of 19:32 local time.

Not tested: a file with the pin set by dragging (dragging onto the Launcher does not exist at present, UNITY-20261223-011); real hardware.
