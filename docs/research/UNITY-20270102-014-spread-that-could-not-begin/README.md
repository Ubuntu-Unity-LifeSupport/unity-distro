# UNITY-20270102-014: after one failed try the spread of windows is gone, and later the shell crashes

Not published. Meant for the unity after +unity38, together with UNITY-20270102-011 and -013.

## What a person meets (up to +unity38)
A click on the icon of the program in front shows all its windows, the spread. If another program holds the keyboard at that moment, the spread does not open. Then:
- the panel keeps the look of a spread (`pictures/panel-in-spread-state.png`), and no click opens a spread any more, for the rest of the session;
- when the windows have been closed and new ones opened, a click can end compiz. The shell comes back by itself within seconds, the windows stay.

Shown once with the package +unity38 and ordinary programs: xterm with its own "Secure Keyboard", and Pluma with two windows (`raw/row1.txt`, `row2.txt`). The crash of 2 January 2027, 11:44:43 UTC on target-desktop is from that row.

**How often?** Rare. The password question of the keyring holds the keyboard too, but it stays the active window, so no spread is asked for (`raw/row3.txt`). After ten tries of the launcher by Alt+F1 and Enter the spread still worked; I think the arrows had gone to other icons in some of them, as a window of the trash was open at the end. `raw/row4.txt` does not show it and says no more than that. Remmina was not tried.

## Cause
`PluginAdapter` noted that the spread was open before it had asked compiz. compiz needs the keyboard for it, does not get it, and tells nobody. Every later try then only asked for a new layout of a spread that was not there, and told Unity that one had ended and begun. At such an end Unity went through compiz' list of windows, which compiz keeps up to date only while a spread is open.

## Repair
- `97935876`: ask the scale plugin for its state instead of remembering. The mark is gone.
- `1afa0f8e`: at the end of a spread go through the windows that exist and were part of it, not through the plugin's list. Also for a window that disappears while the spread is closing; that case is by reading, ten tries on the package did not show it.

- `b83da4c1`: when the spread did not start, take back the marks on the windows. Before, a maximized window got a title bar of its own below the panel (`pictures/maximized-with-title-after-failed-spread.png`); seen with the first two commits in, gone with this one (`pictures/repaired-maximized.png`). It also sets our state again when a spread opened by dragging gets a new layout, by reading only.

The mark had come in 2015 with LP 1517455, to tell "already asked to close" from "open". The state of the plugin tells the same: it changes at the beginning of the closing.

## Tests
No unit test: nothing of ours decides any more, and the class needs compiz. Rows only.

## Rows on target-desktop, 2 January 2027
| row | package +unity38 | repaired (trial plugin) |
|---|---|---|
| keyboard held by xterm, icon clicked | no spread, the panel keeps the spread's look | no spread, the panel stays as it is (`pictures/repaired-panel-normal.png`) |
| xterm closed, clicked again | no spread | opens and closes |
| new windows, clicked | compiz ends at the second click | 4 clicks, opens and closes |
| clicked again 100 ms after closing, the same icon / another program's | open 10 of 10 / closed 10 of 10 | the same |
| left by Esc, a window ended at once | 10 times, compiz goes on | the same |
| Super+Ctrl+W, Super+W | 5 of 5 each | 5 of 5 each |
| filter, then Esc twice | once right | 3 of 3 right |
| from one program's spread to another's | 4 of 5; in the fifth the spread had not been open before | 5 of 5 |
| a new window while the spread is open | stays open | stays open |
| Alt+Tab | 4 of 4 | 4 of 4 |

The rows ran on the commits before a last change, a check for a window without Unity's data in `1afa0f8e`. With that change in, the first three rows, the keys and the filter ran once more, with the same result (`raw/chain-final.txt`).

With `b83da4c1` and the two small commits of -011 and -013 in, the clicks during the closing, the changes from one spread to another, the new window and Alt+Tab ran again, with the same result (`raw/marks-after.txt`).

In `raw/spr-new.txt` the filter row is void, only one window was left; `raw/filter-new.txt` is the repetition.

Not tested: a spread opened by dragging something over an icon; several monitors; real hardware.
