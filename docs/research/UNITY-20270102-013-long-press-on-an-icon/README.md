# UNITY-20270102-013: a launcher icon does nothing when the button is held a little longer

Not published. Meant for the unity after +unity38, together with UNITY-20270102-011 and -014.

## What a person meets (up to +unity38)
Who holds the mouse button on an icon longer than a quarter of a second and lets go in the same place gets nothing: no program, no sign (`pictures/held-for-5s.png`, `let-go.png`). A slow or trembling hand, a worn mouse or a busy machine is enough.

Published +unity37, the icon of System Settings, times between press and release by the X server (`raw/before-u37.txt`):
| held | presses | program started |
|---|---|---|
| up to 246 ms | 82 | 82 |
| 254 ms and more | 38 | 1 |

## Cause
After 250 ms the Launcher takes the press for the beginning of a drag, and the release of a drag starts nothing. A comment in the code states that rule; it is there since 2011. I found no bug or note that wanted "hold and let go = nothing". Launchpad gave the search nothing readable, so that is open.

## Repair
`2bc7a4fd`: the release is a click when the pointer was never 15 points or more away from the place of the press since then, sideways or up and down, each by itself. That is the distance at which Unity itself lets a drag begin. Moved away and back is still a cancel, and so is Esc. Released over another icon it is no click.

Beside it: as long as the pointer has not moved that far, a drag does not change the order of the icons. Before, a trembling hand near the edge could move and pin one.

`c7ee111a`: only the left button counts. Without it, a click of the middle button while the left one was held opened another window of xterm (2 of 2 with the trial plugin; with Pluma nothing was seen, and whether it opens one by a plain middle click was not looked at), and the right one the menu; now neither does (`raw/marks-before.txt`, `marks-after.txt` in the card of -014).

**The price:** who holds an icon, changes their mind and lets go on the spot now starts the program.

## Tests
Eight new ones for the Launcher, by hand with a display. Ten parts were changed or taken out in turn; each time a test fails (`raw/mut.txt`, and `raw/mut2.txt` in the card of -014). Two of the eight, the short press and the cancelled drag, guard what was right before; no such change makes them fail.

## Rows on target-desktop, 2 January 2027 (trial plugin over the package +unity38)
| row | result |
|---|---|
| held for 80, 230, 260, 400 and 1000 ms | 10 of 10 each |
| 400 ms, trembling by 3 to 5 points; the same at the upper edge | 10 of 10 each, order of the icons unchanged |
| moved 30 points away and back; 90 points to the side and back | starts nothing, 5 of 5 each |
| Esc while held, released on the spot | starts nothing, 3 of 3 |
| a short press straight after a cancelled one | starts, 2 of 2 |
| the icon of another running program, 400 ms | the program comes to the front, once |
| the icon of the program in front with two windows, 400 ms, and 80 ms | spread opened and closed in turn, 10 presses each |
| held and dragged to another place; held and dragged to the trash | moved; removed; once each |
| what is typed after a press of 500 ms | arrives in the new window, once, seen on the screen with an earlier version of the repair; no picture kept |

## What only the machine showed
Three faults of earlier versions, all repaired, none of which a unit test had shown:
1. After 250 ms the icon has no place in the Launcher any more, so "released on the same icon" was never true. The test's launcher did not copy that; now it does.
2. The icon stayed invisible until something else painted the Launcher (`pictures/icon-missing-first-version.png`).
3. The picture of the lifted icon holds the keyboard. It had not let go when compiz asked for it, so the spread did not open, and stayed broken. Once compiz ended after it (`raw/crash-bt.txt`, without names of functions; that it was this is my conclusion). That led to UNITY-20270102-014.

Still lost: a long press during which any window opens or closes, as that cancels the drag. At twice the size of the screen the 15 points are half as far for the hand.

Not tested: a touch screen; the Launcher at the bottom; several monitors; real hardware.
