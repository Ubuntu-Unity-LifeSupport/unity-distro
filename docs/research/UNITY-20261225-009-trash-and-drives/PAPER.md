# UNITY-20261225-009: the trash does not open a second time; "Empty Trash" does nothing

Measured on target, 1/2 January 2027, 23:45Z to 00:13Z, live stack with unity +unity35. No build. Scripts and records in this directory; run1 is void (the script looked for the title in the wrong encoding).

## What a person sees
1. The trash is opened from the launcher, by Super+T or by a click, and closed again. For about half a minute nothing happens on the next Super+T or click. 3 of 10 and 2 of 8 presses opened it when pressed every 4 to 20 s; 4 of 4 with pauses
   of 90 s. By mouse: opened, nothing after 5 s, opened after 45 s, nothing after 5 s. How long the window was open (0 to 5 s) makes no difference. Once a press 38 s after the last one was lost too.
2. The trash's icon never shows that its window is open; a second press after the half minute opens one more window and does not bring the first to the front (three trash windows in the picture of run1).
3. Right button on the icon, "Empty Trash…": nothing happens when no window of Nemo is open, which is the ordinary case; the file stayed, 1 of 1. With a Nemo window open Nemo asks and can empty it, 1 of 1.

"gio open trash:" with the same rhythm opens 8 of 8: Nemo is not the cause of 1. No program is started at a lost press (bpftrace).

## Cause
Unity has a file manager of its own for Nemo, unity-shared/NemoFileManager.cpp (since 7.6.0, 2022; for Nautilus there is another one).
- WindowsForLocation() and LocationForWindow() return nothing, always. Nautilus tells on the bus which window shows which place; Nemo does not: its OpenLocations has no windows, and the name org.freedesktop.FileManager1 belongs to
  nemo-desktop, which answers with an empty list while a trash window is open (loc.txt).
- So the icon never gets "running". WindowedLauncherIcon::ActivateLauncherIcon() marks it as "starting" and ignores every further activation until the mark is gone; the mark goes when "running" comes, or at the end of the blinking,
  350 ms x 15 x 3 x 2 = 31.5 s, when the launcher is drawn next.
- EmptyTrash() activates org.Nemo and calls org.Nemo.FileOperations at once; a Nemo just started by that has the name already and the interface not yet: "UnknownMethod" in the journal. CopyFiles() is built the same way.

Measured afterwards (drive.txt): the same holds for the icons of drives and USB sticks (VolumeLauncherIcon uses the same file manager): a second click within half a minute after closing. See also DESIGN.md: with the launch animations "None" and "Blink" the icon stays dead.

## Ways to repair (no code yet)
A. In unity, small: an icon whose file manager cannot tell its windows must not wait for them. The mark "starting" is taken away when a new window of the file manager opens, or after a few seconds. Cures 1, not 2.
B. In unity: EmptyTrash() and CopyFiles() call again when the interface is not there yet, some times within a few seconds. Cures 3.
C. The whole: Nemo tells on the bus which window shows which place, as Nautilus does, and unity reads it. Cures 1 and 2 and gives back spread and focus. Needs a patch in Nemo, which we do not carry: a first publication, May's word.
Recommended: A and B in the next unity after +unity36; C on the list.

Files named here are in `raw/` under other names: run1 is not kept (void), run2 = presses-before, loc = nemo-tells-no-windows, drive = drive-before, ask = asked-by-hand, more = animations-and-order-before, cold = nemo-after-a-cold-start. Single numbers that are in none of them were seen and not kept.
