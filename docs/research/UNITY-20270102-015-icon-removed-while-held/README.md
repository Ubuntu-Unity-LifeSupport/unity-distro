# UNITY-20270102-015: a drive unplugged while its icon is held crashes the shell

Not published. Meant for +unity39, together with UNITY-20270102-011, -013 and -014.

## What a person meets (up to +unity38)
The icon of a drive in the Launcher is held with the mouse for more than a quarter of a second, for instance to move it, and the drive is unplugged meanwhile. When the button is let go, compiz ends. The shell comes back by itself within seconds, the windows stay (by what was seen with other crashes of compiz; none was open in this row).
Shown with the package +unity38 at the first try (`raw/before.txt`). The crash of 2 January 2027, 13:06:30 UTC on target-desktop is from that row.

## Cause
The held icon is shown by a small window of its own. When the icon was removed, the window stayed, and the release asked the removed icon for its place. The code is old; the published versions before +unity38 have it too, by reading.

## Repair
`1ff90e1c`: the window goes together with the icon, and lets go of the keyboard that it held. The release then finds nothing to do.

## Tests
One new test for the Launcher, by hand with a display. Without the repair it crashes (`raw/mut3.txt`).

## Rows on target-desktop, 2 January 2027
The drive is a file on a loop device, unplugging is its removal.
| row | package +unity38 | repaired (trial plugin) |
|---|---|---|
| held, unplugged, let go in the same place | compiz ends, 1 of 1 | compiz goes on, 5 of 5 |
| held, unplugged, moved on, let go | not run | compiz goes on, 3 of 3 |
| afterwards a press of 500 ms on another icon | | its program starts |

These rows ran before a last change, the question whether there is such a window at all. With it, 2 of 2 in the first row, in a plugin that had UNITY-20270102-005 in it as well (`raw/after-final.txt`); `raw/tests.txt` has both in too.

A program that ends while its icon is held should not be a case, as a closing window cancels the drag first; by reading, not run.
Not tested: a real drive on a real port.
