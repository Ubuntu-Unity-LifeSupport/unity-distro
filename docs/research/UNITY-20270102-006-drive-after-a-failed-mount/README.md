# UNITY-20270102-006: the icon of a drive does nothing after a cancelled password

Published with unity +unity38, 2 January 2027, 13:59Z (gate and live check: `research/UNITY-20261223-011-pin-by-dragging/`).

## What a person meets (up to +unity37)
- A drive with a password is clicked in the Launcher, and the question for the password is cancelled. The next click on the icon does nothing, for about half a minute. With the launch animations None and Blink, by reading, until something else ends it.
- The password is cancelled twice and then given: two windows of the drive open instead of one (`pictures/two-windows.png`).

Both are older than our changes.

## Cause
`VolumeImp::Mount()` told only that a drive had been mounted. After a failure the icon stayed marked as "starting" and ignored clicks. Each click had also left behind what it wanted to do after the mounting, and the next success did all of it.

## Repair
- `0a4751f6`: the volume tells a failure too. The icon then ends "starting" and forgets what waited. While a question is open, a second one is not asked for. If the icon goes while a question is open, the answer does not touch it any more.
- `a9281ee3`: a test of `CallWhenReady` has the name of what it tests, and the comment in the code says what the check of the clock is for.

## Tests
Two new ones for the volume, which run in the package build, and three for the icon, run by hand with a display. Five parts of the repair were taken out in turn: for four a test fails, for the fifth the test program crashes. A sixth, mounting only once, is covered by another line for opening; it will matter for files dropped on a drive.

## Rows on target-desktop, 2 January 2027, with the package +unity38 (source `10324c35`, sha256 in `raw/installed.txt`)
The drive is a file of 60 MB with a password on a loop device. Scripts in `tests/`.

| row | +unity37 | +unity38 |
|---|---|---|
| cancelled, clicked again | 3 s later nothing, 40 s after that the question | 2 s later the question, 3 of 3 |
| cancelled several times, then the password | two windows after two | one window after four |
| wrong password three times, then the right one | not run | the question again at each click, then one window |
| launch animation None, Pulse, Blink: cancelled, clicked again | not run | the question, once each |
| the drive taken away while the question is open | not run | the question goes, compiz goes on, 3 of 3 |
| cancelled, then a program dragged from the Dash to the place above the drive, then the password | | one window; the order of the icons the same after a new login (`pictures/pinned-beside-the-drive.png`) |

In the first run of `raw/rows.txt` the last row had no question to begin with. It was run again three times (`raw/drive-taken-away.txt`).

A click that lasts longer than 250 ms on any icon starts nothing. That is another fault, UNITY-20270102-013. In one of the three tries the first click brought no question and the second did, probably for that reason; its length was not measured.

## Not changed
- After a wrong password the question closes without a word.
- If the question is hidden behind another window, a click on the icon does nothing (UNITY-20270102-011). While it is open, Nemo cannot open the drive either: "already pending".

Not tested: a real USB stick; real hardware; several monitors; Nautilus.
