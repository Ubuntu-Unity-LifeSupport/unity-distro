# UNITY-20261223-006: control center, wallpaper preview and highlight under the mouse

Package: unity-control-center 15.04.0+23.04.20230220-0ubuntu13+unity6 (on the published +unity5). Machine: target-desktop-2, 2026-12-28. State: rows done with a test build of the same code, the main ones again with the release build; published 2026-12-28.
Origin: two items of the survey of outside patches, by c4pp4
([gentoo-unity7](https://github.com/c4pp4/gentoo-unity7/tree/master/unity-base/unity-control-center/files)). The third one there, the hotspot button, needs Wi-Fi hardware and is not part of this.

## A. The preview of the wallpaper is rendered again and again

**Seen.** With a wallpaper of 7680 x 4320, opening Appearance opened the wallpaper's file **59 times within 25 s** (strace, one run of 30 s; strace itself slows the panel). One draw opens the file about five times, so that is about 12 draws.

**Cause.** `preview_draw_cb` renders the preview from the whole image at every draw, and the panel is drawn again whenever the list of wallpapers gets another entry.

**Change.** The patch as it is: the rendered preview of a static background is kept until `update_preview` is called, which every change of the background or its settings goes through. A slideshow is rendered as before, at every draw; that gap stays. Each draw still reads the file once, to see whether it is a slideshow; the costly part, decoding and scaling, is done once per change.

**A change from outside while the panel is open** (gsettings; coordinator's question): the preview stays old today already, before the patch: the desktop showed the new picture, the preview still the old one after the mouse
had moved over it. The panel does not listen to that setting, so the patch loses nothing there. One difference, seen in the rows below: a picture file overwritten in place under the same name shows up at the next draw today, and
only at the next change or opening with the patch.

**Measured**, wallpaper 7680 x 4320, session unlocked, three runs of 25 s each:

| | +unity5 | with the patch |
|---|---|---|
| processor time of the panel | 3.9, 4.8, 5.0 s | 2.3, 2.1, 2.1 s |
| the panel is busy | to the end of the 25 s, each time | until second 6 or 7 |
| opens of the wallpaper's file in 28 s (strace, 1 run) | 167 | 43 |

## B. No highlight under the mouse

**Seen.** In the overview of all settings nothing changes when the mouse is over an item (Appearance, one look).

**Cause.** `cc_shell_item_view_init` sets a transparent background for the normal state with `gtk_widget_override_background_color`, which holds in every state and hides the theme's highlight.

**Change.** The patch as it is: a style rule makes only items transparent that are neither selected nor under the mouse.

## Rows

Full record: [gate/target-test.txt](gate/target-test.txt).

| The preview after | +unity5 | with the patch |
|---|---|---|
| another wallpaper chosen in the panel | follows | follows |
| another placement; vertical, then horizontal gradient | not run | follows |
| a change from outside while the panel is open | old picture | old picture |
| the file replaced under the same name, panel open | new picture | **old picture until the next change or opening** |
| the panel opened again after either | right | right |

| The overview | +unity5 | with the patch |
|---|---|---|
| pointer on an item, Yaru-dark (our default) | nothing | highlighted |
| item chosen with the keyboard, Yaru-dark | a thin frame | filled, readable |
| pointer / keyboard in GTK's own theme (Adwaita; the test user's theme is not installed) | nothing / not run | highlighted / filled |
| pointer / keyboard in Ambiance | not run | nothing (the theme has no such style) / filled |
| pointer / keyboard in HighContrast | not run | hardly visible / filled |
| theme changed while open; back from a panel, pointer moved away | not run | follows; no highlight left behind |

The window cannot be resized. Closing it 0.6 to 3 s after the start leaves no process and no critical message, in both versions. All 18 panels open, no critical message, in both. Memory grows by about 4 MB each time Appearance is
opened again in the same window, in both versions alike (75 to 102 MB and 76 to 103 MB over eight openings); not our change, not looked into.

**Not covered:** a slideshow (rendered at every draw as before, by reading), a picture added and removed, swapped colours.

Known: a picture that cannot be read at the first draw and can be read later stays a plain colour until the next change.

The git author of both commits is NeiroNext; c4pp4 is named as the author of the patches in the commit messages and the changelog.

Source of the patches, fixed revisions of c4pp4/gentoo-unity7: `5bd9d87cfa74` (preview, 2026-11-17) and `dce8cd61165a` (highlight, 2026-10-26). The hunks are unchanged; both originals carry a Signed-off-by of c4pp4 without an address.

## Publication

- Database backup: `/home/claude/backups/UNITY-20261223-006-20261228T171800Z`, 16 files, complete, equal to live; list sha256 `5ed96ee62e8c2552ddcb814ef2c45197ef4ddd1f4a7b53f9e99e26662fd3c5dd`.
- Snapshot `unity-resolute-20261223-006`: the live `unity-resolute-20261223-005` plus the source, four .deb and two .ddeb of +unity6, nothing removed or changed (gate/snapshot-diff.txt); pool files equal the manifest (gate/pool-check.txt).
- New binary names against the live publication: none.
- Published 2026-12-28 17:24:18Z; checked on the test machine from our repository: gate/target-verification.txt.
