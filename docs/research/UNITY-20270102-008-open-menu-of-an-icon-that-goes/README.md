# UNITY-20270102-008: the service read a removed entry to close its open menu

Published with unity +unity38, 2 January 2027, 13:59Z (gate and live check: `research/UNITY-20261223-011-pin-by-dragging/`). **Nobody sees a difference.** Found by reading, in the review of UNITY-20270102-002.

## Fault
A program with an open menu in the panel ends. The indicator sends "entry-removed" and frees the entry at once (application indicator and appmenu indicator, by their sources). `on_removed_idle` in `services/panel-service.c` runs later and took the menu from the freed entry, to find out whether it is the open one. The value was only compared, so the worst to expect was a menu that stays open.

The work is done later on purpose: an entry that is removed and added again at once must keep its open menu and its place.

## Repair
`6babc6ec` (in the rows still `dedead86`, the same patch), on +unity37: the address of the entry is compared with the one the service keeps for the open menu. Nothing is read from the entry. The folded menu of a narrow panel is left as it was.

## Tests
Two in `test-panel-service`, 33 pass: the menu closes although the entry was cleared right after the signal; it stays open when the entry is added again at once. With the old line the first one fails.

## Rows on target-desktop-2, 2 January 2027
The menu is open, its program ends. Pass: the menu is gone, the service goes on.

| | +unity37 | with the change | the package +unity38 |
|---|---|---|---|
| menu of a tray icon | 20 of 20 | 6 of 6 | 6 of 6 |
| menu of a window (calculator) | 10 of 10 | 6 of 6 | 6 of 6 |

So the fault was not seen in the published version. Three rounds of `trayrow.sh` of UNITY-20270102-002 with the change: as before.
