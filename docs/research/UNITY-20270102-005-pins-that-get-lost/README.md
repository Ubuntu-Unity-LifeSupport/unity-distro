# UNITY-20270102-005: pins of the Launcher get lost

Not published. Meant for the unity after +unity39.

## What a person meets (up to +unity38)
A program or a drive pinned to the Launcher loses its place for good when it was missing for a while:
- missing at the login and back later: gone as soon as any other icon is moved or pinned;
- missing for more than 5 seconds during the session (by the code; measured with 9): gone at once.
Shown once each with the package +unity38 (`raw/before-u38.txt`). The desktop file of xterm was moved away and back by hand, as a stand-in for a program that is missing.
A refresh of a snap is not such a case: Firefox taken to its older revision and back kept its file and its pin (`raw/snap1.txt`).

## Cause
The list was written from the icons that were shown, and "the person unpinned it" and "it is not there" ended in the same call. The code is from 2012 to 2016.
GNOME Shell only hides a missing program, but loses it too at the next change of the list (appFavorites.js, read on GitHub's mirror).

## Known since 2012
Launchpad 1061715, "Launcher items removed when .desktop file disappears for running sessions", status Incomplete, read on 2 January 2027 after the repair was written. The reporter lost a pin in an upgrade that moved a desktop file to another package, and asked for what the repair does: keep the entry, hide the icon, show it again when the program is back. No fix is named there.
Two more by their titles and descriptions, 1969307 and 2079000, say that Firefox as a snap keeps losing its pin. Whether this repair helps there is open: I could not bring that about by a refresh.

## Repair
The rule: only the person takes a pin out of the list.
- `b83b6400`: an entry whose file is missing is not dropped when the list is read.
- `c953c232`: entries without an icon stay when the list is saved, next to their neighbour. The icon is pinned again when the program starts or the drive is plugged in, otherwise at the next login. Unpinning removes every entry of a program, also one that names it by its full path.
- `a2fde297`: a deleted desktop file or an unplugged drive takes the icon away, not the entry.
58 lines more, without the tests.

Dragging a pinned drive to the trash unpins it, because that is something the person does with the pin. Before, the pin went when the drive was really gone. Ejecting it by the menu or unplugging it does not.

**What a person sees of it:** a program that is uninstalled and installed again later is pinned again, when it starts or at the next login. By reading; the rows only move a desktop file away.

## Tests
New ones in four test programs. The parts were taken out in turn, and each time a test fails (`raw/mut.txt`, `raw/mut4.txt`). Two old tests asked that an entry without its file is thrown away; they were changed on purpose.

## Rows on target-desktop, 2 January 2027 (trial plugins over the package +unity38), once each
| row | result | file |
|---|---|---|
| the two cases above | the pin stays | `rows1.txt` |
| a pinned drive unplugged, another icon moved, plugged in again | entry kept, the icon back between its neighbours (`pictures/drive-plugged-in-again.png`, after two more icons were moved) | `rows1.txt` |
| a pinned launcher file on a drive that is mounted after the login | the entry stays; the icon is there at the next login (`pictures/late-pin-back.png`) | `rows3.txt` |
| a program dragged to the trash | gone from the list | `rows2.txt` |
| unpinned by the menu, another icon moved | gone | `rows4.txt` |
| an entry with the full path of a program, unpinned by the menu, another icon moved, new login | gone | `rows4.txt` |
| a running program, its file gone for 9 s, then closed and started again | entry kept, pinned again at the start; the icon stays when it is closed | `rows4.txt`; the last by `pictures/xterm-closed-icon-stays.png` |

**Owed on the package:** an entry without an icon, another program pinned by dragging right beside its neighbour, the order after a new login; and the rows of `rows1.txt` to `rows3.txt`. They ran on an earlier version, without the removal of every entry of a program and without the last changes for running programs and drives. Void: the drag to the trash in `rows1.txt` (it did not reach the trash) and the launcher file in `rows2.txt` (the file was not a valid one).
The window about a system fault in the pictures comes from older reports on that machine, as I saw in its list of reports; the list is not kept here.

## Limits, by reading
- Entries of programs that never come back stay in the list, unseen.
- Two paths to one file that differ by a link count as two programs.
- A drive whose label changes counts as another drive.
- A request over the bus to pin a program whose entry is there already does nothing until the program starts or the next login; a request to unpin does nothing when the program runs and its file was deleted meanwhile.
- A pin added from outside next to a missing one can come to another place.
- When one of two entries for the same program is taken out from outside, for instance with gsettings, the other goes too. The same when an entry is written anew in another way there.
- A drive that can't be ejected stays in the Launcher after a drag to the trash, at the place it had last on the way, as before. New is that it is no longer pinned there: when another icon is moved or pinned then, the place of all drives that aren't pinned can come to be there. Moving the icon to where it belongs pins it again.
- A program whose desktop file is only found after its start is not pinned again at that start.
- When a program with a kept entry starts in the very moment in which another one is dragged to the Launcher, the gap for it loses its place until the mouse moves again.
- A pin that stands after the running programs in the list is not pinned when the program runs already at the start of the Launcher. Its entry stays.

Not tested: a pinned drive missing at the login; real drives; several monitors.
