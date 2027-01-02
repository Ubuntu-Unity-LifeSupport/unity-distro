# UNITY-20270102-001: the tooltip of a launcher icon comes up in the corner of the screen

Published with unity +unity37, 2 January 2027, 09:19Z (gate and live check: `research/UNITY-20261225-009-trash-and-drives/`).

## What a person sees
The pointer comes to an icon of the Launcher and stays. Within half a second a program above it closes, and the icons move up. The name of the icon then does not appear beside it but in the top left corner of the screen, over the panel, half cut off by the edge (`rows/u36-closed.png`; beside the icon, as it should be: `rows/u36-control.png`). It was still there after 20 seconds with the pointer in its place, and goes after the pointer leaves. Nothing closes and nothing is lost.

## Cause
`TooltipManager` shows the tooltip 0.5 s after the pointer came to an icon. Only a movement of the pointer over the Launcher or its leaving stops that timer. The icon under the pointer also changes without a movement: `Launcher::DrawContent` looks at every frame, and `OnIconRemoved` takes the icon away. The icon then gets `mouse_leave`, and `_last_monitor` becomes -1. `LauncherIcon::ShowTooltip` used that as an index: `_center[-1]`, a read outside of the vector.

Our packages are built without the C++ library's check of such indexes, so the place is made of whatever bytes stand there. In a build with the check compiz ends by an abort. That is how it was found, in a trial build for UNITY-20261223-011, with a drag.

`_last_monitor` is set only when the pointer enters or leaves an icon. The other functions that use it take 0 for a negative value or only compare it.

Not fixed elsewhere: the same lines stand in the team's `ubuntu/devel` (head `6f01ccb`). One web search for the names of the functions, 2 January 2027: no report.

## Repair
`d63a46c1` on `99a27a17`: `ShowTooltip` returns when the pointer has left the icon. Four lines and a test.

One thing that changes with it, read, not tested: the tooltip "installed" of the software centre's icon is not shown if the pointer had been on that icon before and has left it. Before, it came up in the corner.

## Tests
`rows/tests.txt`: all 153 of `test-launcher-icon` pass. The new one ends by an abort if the guard is taken out.

## Rows on target-desktop-2, 2 January 2027
| row | published +unity36 (`rows/u36.txt`) | with the repair (`rows/repaired.txt`) |
|---|---|---|
| a program closes within half a second after the pointer came: the one above it, or the one under the pointer | 12 tries, monitor -1 asked for in 11, compiz goes on; tooltip in the corner (seen once, the one picture taken) | 6 tries, monitor -1 never asked for, compiz goes on |
| the program above closes just before the pointer stands, the icons move 0.03 to 0.13 s after it | not run | 4 of 4: no tooltip, neither beside the icon nor in the corner |
| control, nothing closes | tooltip beside the icon | tooltip beside the icon (`rows/repaired-control.png`) |

With the package +unity37 (`rows/u37.txt`): closed twice, no tooltip in the corner (`rows/u37-closed.png`); control as before (`rows/u37-control.png`); "Invalid monitor index" 0 times in the journal.

The plugin in the column "with the repair" is a build without optimisation from the test root, not the package. It has the library's check, so it would end where the published one only misplaces the tooltip.

Not tested: a Launcher that hides; the Launcher at the bottom; two monitors; real hardware. The guard does not depend on these (read).
