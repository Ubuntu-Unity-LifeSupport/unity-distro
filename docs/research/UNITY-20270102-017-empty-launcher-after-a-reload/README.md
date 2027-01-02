# UNITY-20270102-017: the launcher is empty after the shell has been loaded again

Published with unity +unity38, 2 January 2027, 13:59Z (gate and live check: `research/UNITY-20261223-011-pin-by-dragging/`). Seen with +unity37.

## What a person sees
A file is dragged from the desktop or from a folder and let go over the Launcher. Nothing happens, as the Launcher took nothing. Later the low graphics mode is switched on or off, and all pinned programs are gone from the Launcher; only the Dash button and the trash are left (`rows/u37-empty.png`). Switching once more does not help. Logging out and in brings them back; the saved list is whole.

With +unity38 the icons stay.

## Cause
When something is dragged over the Launcher, nux keeps a reference to it and lets it go when the drag leaves. After a drop no "leave" comes. In the versions from 7.7 on, the Launcher's functions for a drag were empty and did not let go either.

Low graphics loads the shell plugin again in the running process. The old Launcher then lives on with its icons, and their programs stay marked as having one. The new Launcher makes no icon for a program with that mark.

The mark and the reference are read in the code; that the old icons are still alive in this case was not measured. The rows fit.

What loads the shell again in a running session, by reading: a change of `com.canonical.Unity lowgfx`, and a tool that changes compiz' list of plugins. Not a login, and not a new start after a crash.

## Repair
In `1323f4ec` of UNITY-20261223-011, found there with a drop that was accepted: the Launcher's area is let go when it is taken down.

## Rows on target-desktop-2, 2 January 2027
+unity37 with nux +unity4. A new login before each, one step, then the shell loaded again twice by changing the profile with the tool that Unity itself calls for low graphics; pinned programs seen at their places (`rows/steps-u37.txt`). The setting itself was not switched.

| step | before | after |
|---|---|---|
| a file from the desktop, let go over the Launcher | 5 | 0 |
| the same file led over the Launcher and back to its place | 5 | 5 |
| a program out of the Dash, let go over the Launcher | 5 | 5 |
| a program out of the Dash, let go over the trash | 5 | 5 |

After the login that followed the first row: 5 again.

+unity38: two files pinned in this way, 7 icons before and after each of six reloads; a file held over the Launcher while the shell is loaded again: all there. The first row of the table with the published +unity38: 6 before, 6 and 6 after.

Not run: +unity37 with the nux before it, +unity3; so it is open whether the newer nux has a part in it. Two monitors.
