# UNITY-20270102-005: pins of the Launcher get lost

Not published. Meant for the unity after +unity39.

## What a person meets (up to +unity38)
A program or a drive pinned to the Launcher loses its place for good when it was missing for a while:
- missing at the login and back later: gone as soon as any other icon is moved or pinned;
- missing for more than 5 seconds during the session: gone at once.
Shown once each with the package +unity38 (`raw/before-u38.txt`). The desktop file of xterm was moved away and back by hand, as a stand-in for a program that is missing.
A refresh of a snap is not such a case: Firefox taken to its older revision and back kept its file and its pin (`raw/snap1.txt`).

## Cause
The list was written from the icons that were shown, and "the person unpinned it" and "it is not there" ended in the same call. The code is from 2012 to 2016.
GNOME Shell only hides a missing program, but loses it too at the next change of the list (appFavorites.js, read on GitHub's mirror).

## Repair
The rule: only the person takes a pin out of the list.
- `b83b6400`: an entry whose file is missing is not dropped when the list is read.
- `c953c232`: entries without an icon stay when the list is saved, next to their neighbour. The icon is pinned again when the program starts or the drive is plugged in, otherwise at the next login. Unpinning removes every entry of a program, also one that names it by its full path.
- `a2fde297`: a deleted desktop file or an unplugged drive takes the icon away, not the entry.
58 lines more, without the tests.

Dragging a pinned drive to the trash unpins it, as before, because that is something the person does with the pin. Ejecting it by the menu or unplugging it does not.

**What a person sees of it:** a program that is uninstalled and installed again later is pinned again.

## Tests
New ones in four test programs. The parts were taken out in turn, and each time a test fails (`raw/mut.txt`, `raw/mut4.txt`). Two old tests asked that an entry without its file is thrown away; they were changed on purpose.

## Rows on target-desktop, 2 January 2027 (trial plugins over the package +unity38), once each
| row | result | file |
|---|---|---|
| the two cases above | the pin stays | `rows1.txt` |
| a pinned drive unplugged, another icon moved, plugged in again | back in its place | `rows1.txt` |
| a pinned launcher file on a drive that is mounted after the login | the entry stays; the icon is there at the next login (`pictures/late-pin-back.png`) | `rows3.txt` |
| a program dragged to the trash | gone from the list | `rows2.txt` |
| unpinned by the menu, another icon moved | gone | `rows4.txt` |
| an entry with the full path of a program, unpinned by the menu, another icon moved, new login | gone | `rows4.txt` |
| a running program, its file gone for 9 s, then closed and started again | entry kept, pinned again at the start; the icon stays when it is closed | `rows4.txt`; the last by a picture that is not kept here |

The rows of `rows1.txt` to `rows3.txt` ran on an earlier version, without the removal of every entry of a program and without the last changes for running programs and drives. Void: the drag to the trash in `rows1.txt` (it did not reach the trash) and the launcher file in `rows2.txt` (the file was not a valid one).
The window about a system fault in the picture comes from older reports on that machine; the newest was written before these rows.

## Limits, by reading
- Entries of programs that never come back stay in the list, unseen.
- Two paths to one file that differ by a link count as two programs.
- A drive whose label changes counts as another drive.
- A request over the bus to pin a program whose entry is there already does nothing until the program starts or the next login; a request to unpin does nothing when the program runs and its file was deleted meanwhile.
- A pin added from outside next to a missing one can come to another place.
- A pin that stands after the running programs in the list is not pinned when the program runs already at the start of the Launcher. Its entry stays.

Not tested: a pinned drive missing at the login; real drives; several monitors.
