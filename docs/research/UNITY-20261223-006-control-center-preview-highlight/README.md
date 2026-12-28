# UNITY-20261223-006: control center, wallpaper preview and highlight under the mouse

Package: unity-control-center 15.04.0+23.04.20230220-0ubuntu13+unity5. Machine: target-desktop-2, 2026-12-28. State: both faults seen, changes taken; not built.
Origin: two items of the survey of outside patches, by c4pp4
([gentoo-unity7](https://github.com/c4pp4/gentoo-unity7/tree/master/unity-base/unity-control-center/files)). The third one there, the hotspot button, needs Wi-Fi hardware and is not part of this.

## A. The preview of the wallpaper is rendered again and again

**Seen.** With a wallpaper of 7680 x 4320, opening Appearance opened the wallpaper's file **59 times within 25 s** (strace, one run of 30 s; strace itself slows the panel). Once or twice would do.

**Cause.** `preview_draw_cb` renders the preview from the whole image at every draw, and the panel is drawn again whenever the list of wallpapers gets another entry.

**Change.** The patch as it is: the rendered preview of a static background is kept until `update_preview` is called, which every change of the background or its settings goes through. A slideshow is rendered as before.

**A change from outside while the panel is open** (gsettings; coordinator's question): the preview stays old today already, before the patch: the desktop showed the new picture, the preview still the old one after the mouse
had moved over it. The panel does not listen to that setting, so the patch loses nothing there. One difference by reading: a picture file overwritten in place under the same name shows up at the next draw today, and
only at the next change or opening with the patch.

**Not shown:** a gain in seconds. A first timing (CPU use until the panel is quiet) gave 7.7 to 8.0 s with a small wallpaper and 6.8 s with the big one, while builds were running on the same host: no use. To be
repeated on a quiet host, before and after.

## B. No highlight under the mouse

**Seen.** In the overview of all settings nothing changes when the mouse is over an item (Appearance, one look).

**Cause.** `cc_shell_item_view_init` sets a transparent background for the normal state with `gtk_widget_override_background_color`, which holds in every state and hides the theme's highlight.

**Change.** The patch as it is: a style rule makes only items transparent that are neither selected nor under the mouse.

## Rows planned with the built package

- A: number of times the file is opened, before and after; time until the panel is quiet, three runs each; the preview follows a change of picture, of placement and of colour, and a slideshow.
- B: a picture of an item under the mouse and of a selected one, in the default theme, Ambiance, Yaru-dark and HighContrast; keyboard focus without the mouse; the change of theme while the window is open.
