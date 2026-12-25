# UNITY-20261225-003: the keyboard indicator showed a globe for every layout

Package: indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity6 (on the published +unity5). Found by the layout
measuring of UNITY-20261223-014 (row 19). Test machine: VirtualBox, the fully published stack with unity +unity27,
2026-12-25. Raw output: `raw/`; scripts: `tests/`; pictures: `pictures/`.

## What the user saw

The panel's keyboard indicator and every row of its layout menu showed the same globe, whatever layout was active:
`pictures/panel-before-unity5-after-unity6.png` and `pictures/menu-before-unity5-after-unity6.png`, left halves.

## Cause

- The indicator chooses the icon of a layout in this order (`lib/source.vala`): the icon an input method engine
  names; then the icon theme's `indicator-keyboard-<Short name>` (with `-<n>` when two layouts share the short name);
  and only if the theme has none, a drawing of its own: a rounded box with the short name cut out.
- The Unity session's icon theme is Yaru-purple-dark (set by `20_ubuntu-unity.gschema.override` of
  ubuntu-unity-settings), which inherits Yaru through Yaru-purple and Yaru-dark. The stock package yaru-theme-unity
  26.04.5.1ubuntu ships 571 such names in `Yaru/22x22/panel/` and again in Yaru-dark, and every one is a symbolic link
  to `language.svg`, a globe (`raw/theme-links.txt`). So the theme lookup succeeded for every layout with the same
  picture.
- Shown on the published version: with the session's icon theme switched to one without these names (Adwaita) the
  same running indicator exported its own drawing, and under ubuntu-mono-dark, whose 571 icons are real files, the
  theme's icon (`raw/control-c1-unity5.txt`, `pictures/panel-yaru-vs-adwaita.png`; first looks at the same:
  `raw/theme-facts.txt`, `raw/theme-switch-t1.txt`, `raw/exported-icons-three-themes.txt`).
- Stock Ubuntu Unity 26.04 has the same theme package and the same indicator code in this place (our +unity1 to
  +unity5 did not touch it), so it should show the globe too. That is inferred from the packages; no stock machine was run.

Elsewhere: not fixed in Ubuntu (0ubuntu4 in 26.10 is packaging only). Yaru's issue 3802 (open since 2022-12-13, no
comments) describes exactly this; the links came with Yaru commit 5aef2b42 (2021) and are generated from a list.
Ayatana's keyboard indicator ships its own 318 icons and draws nothing. The Gentoo overlay c4pp4/gentoo-unity7 has no
change for it. GitLab's ubuntu-unity issue tracker was not reached; Debian and openSUSE were not searched.

## The change

1. **A theme icon that is only a link to a picture naming no layout counts as missing** (commit a8f7b8b). The rule:
   the file the theme lookup returns; if it is a symbolic link, it is resolved fully; it counts as missing only if
   the final file's name does not begin with `indicator-keyboard-`. No file name, a link that cannot be resolved, or
   a regular file: the theme's icon is used as before. The indicator then draws the short name as it always did for
   a theme without these icons. If the drawing is not possible, the theme's icon is still used. A theme that links a
   layout's name to a real letter picture under another file name would be drawn over as well; on the test machine
   only Yaru and Yaru-dark have links at all (`raw/theme-links.txt`).
2. **The drawing takes the colour of the panel's text from the GTK theme** (commit 6809e8d), with the style path and
   the three classes Unity's panel uses for its items (read in our unity source at +unity12), instead of a fixed mid
   grey that was dim on the dark panel and hard to read on a light one
   (`pictures/panel-grey-vs-theme-colour.png`, `pictures/menu-grey-vs-theme-colour.png`: grey left; made with two
   earlier test builds, for which no script output was kept).
3. **The icons are drawn again when the GTK theme changes** (commit 12f6bea). Found by the verifier: the drawing was
   repeated only when the icon theme changed, so with change 2 a switch of the GTK theme alone left the old colour.
   Shown on the first gate build: the box stayed white on the light panel until the icon theme changed too
   (`raw/gtk-theme-only-first-gate-build.txt`, `pictures/panel-gtk-theme-only-first-gate-build.png`, second row).
   The session's own dark/light switch changes the GTK theme first and the icon theme second, which hid it.

If Yaru ever ships real layout icons, they are used; if it drops the links, the indicator draws as it does now.

## Before and after (`raw/control-c1-unity5.txt`, `raw/after-gate2-n3-c4-y4.txt`)

What the indicator exports as its panel icon, read from the session bus, with the layouts us, ru, gb:

| Icon theme | +unity5 | +unity6 |
|---|---|---|
| the default (Yaru: links to a globe) | theme name for all three | drawn for all three |
| Adwaita (no such names) | drawn | drawn |
| ubuntu-mono-dark (real letter files) | theme name | theme name |
| test theme: En-1 a real file | theme name | theme name |
| test theme: En-2 a link to the En-1 file | theme name | theme name |
| test theme: Ru a link to a generic picture | theme name | drawn |

Pictures, dark and light theme: the panel shows En with subscript 1, Ru, En with subscript 2, and each row of the
layout menu has its own icon (`pictures/panel-before-unity5-after-unity6.png`, `menu-before-unity5-after-unity6.png`).
Left halves: +unity5, the session whose lines open `raw/restarts-rp-unity5.txt` (indicator PID 128426). Right halves:
+unity6, the picture set n3 of `raw/after-gate2-n3-c4-y4.txt` (PID 155343), in the session opened by the new login
recorded in `raw/gate2-install-gt-t1.txt`.

## The colour follows the theme (`raw/gate2-install-gt-t1.txt`, `pictures/panel-theme-steps-gate2.png`)

On the final build, one panel picture per step, top to bottom: start (dark); GTK theme alone to light; icon theme to
light as well; GTK theme alone back to dark; icon theme back; icon theme alone to light; and back; the session's own
switch (the appearance indicator's "Switch theme", by keys); the same switch again. The drawn box is dark on the
light panel and white on the dark one at every step, also where the theme's own icons do not fit the panel because
only one of the two themes was changed. The exported image changes with the GTK theme (332 and 353 bytes) and not
with the icon theme alone.

## The drawing path, many times

A patch in the Gentoo overlay says the indicator's drawing code crashes there. Not seen here, on either version, with
an icon theme that makes the indicator draw: 60 icon theme changes, 30 edits of the layout list, 20 GTK theme
changes and 10 restarts of the service; the same process until the restarts, systemd counted no restart, no core
dump, no warning line.
- +unity5 (`raw/many-y2-unpatched.txt`): the indicator's memory 42.2 to 43.2 MB, 39.8 MB after the restarts. The
  script's two last reads of the exported icon are empty there (taken right after a restart; the same row repeated
  later on +unity5, `raw/many-y5-unity5-with-panel-pictures.txt`, has them).
- +unity6 (`raw/after-gate2-n3-c4-y4.txt`): the indicator 44.4 to 45.0 MB, 39.8 MB after the restarts and 41.4 MB at
  the end; the panel service 48.0 MB before and 49.2 MB after; compiz 176.8 and 177.5 MB. The panel after the row:
  `pictures/panel-after-many-times-row-unity6.png`.
A first row, `raw/many-y1-unpatched.txt`, changed only the current layout 100 times, which does not draw again (the
icon is kept per layout); it shows only that switching is harmless.

## Upgrade in a running session

Shown with the first gate build, which has the same rule: after the package is installed the running indicator
keeps the globe; after a restart of its service the panel shows the drawn name, without a new login
(`raw/upgrade-in-session-first-gate-build.txt`, `pictures/panel-upgrade-in-session-first-gate-build.png`). The final
build was installed and followed by a new login (`raw/gate2-install-gt-t1.txt`).

Once, with the first test build, the indicator was missing from the panel after its service had been restarted,
until the next login. It did not happen again: twelve restarts in a row on +unity5 (`raw/restarts-rp-unity5.txt`,
`pictures/panel-restarts-unity5.png`; the panel service logged "Could not activate service" at each of them and
kept the indicator), the restart after the upgrade above, and ten restarts in each many-times row. Not explained.

## Another indicator disappears in the many-times row, with or without this change

After the many-times row the appearance indicator (the brush at the left of the indicators) is missing from the
panel, while its process keeps running; it is back after the next login. Once it came back in the same session,
when both themes were switched to the light ones right after the row (the first gate build's picture set,
`pictures/panel-appearance-indicator-back-on-theme-switch.png`: dark, then light seconds later; no script output was
kept for that set); in the other cases it was still missing 45 s and ten minutes later. `pictures/panel-after-many-times-row-unity6.png`
shows it on +unity6, and the same row on the published +unity5 does the same
(`raw/many-y5-unity5-with-panel-pictures.txt`, `pictures/panel-appearance-indicator-many-row-unity5.png`: before, right
after, 45 s after). One change of the icon theme and back, or twenty changes of the GTK theme alone, do not remove it
(`raw/appearance-indicator-unity5.txt`, `pictures/panel-appearance-indicator-unity5.png`; its first row is the old
session, where the brush was still missing ten minutes after the row on +unity6). Which step of the row does it
was not narrowed down. It is not caused by this change and is noted for the task on that indicator
(UNITY-20261222-015). The smoke check does not see it: the process is there.

## Limits

- **Scaled panel.** The drawing is a fixed image of 22 pixels. At Unity's interface scale 2 it is stretched: readable,
  but softer than the theme icons beside it (`pictures/scale2-theme-colour-host-screenshot.png`, taken with the second
  test build; no script output was kept for it).
- The drawn icon is a filled box, heavier than the outline icons beside it (the letter icons of ubuntu-mono are
  filled boxes too).
- The same drawing is used on the panel and in the menu rows; a theme whose panel and menus have opposite text
  colours would get the panel's colour in the menu. Not the case under Yaru-dark or Yaru.
- A GTK theme without rules for Unity's panel would give GTK's default text colour; not tested.
- The package's build test (`indicator-keyboard-test`, 12 cases, passes) starts the service without `--use-gtk` and
  does not reach the icon choice or the drawing. The evidence is the rows on the test machine.
- Not tested: real hardware; input method engines with their own icons; the login screen; other GTK themes than
  Yaru-dark and Yaru.

## The build and the test machine

- Built from 3b44ae1 (commits a8f7b8b, 9824e77, 6809e8d, f5541a2, 12f6bea, 3b44ae1 on 308699d). The changelog
  entry's time, 16:55:06 UTC, is the clock when it was written; the last two commits carry 16:55:51 and 16:55:55,
  because one commit message was reworded after it; binaries
  indicator-keyboard and indicator-keyboard-dbgsym, both names already published. Three earlier builds were made: two
  for the pictures of the colour, and a first gate build before the verifier's finding.
- Smoke check before the upgrade and on +unity6: equal except two image loader processes (glycin-image-rs, bwrap) in the second, which the other smoke checks of
  the day sometimes have and sometimes lack
  (`raw/smoke-before.txt`, `raw/smoke-after-unity6.txt`).
- Stack comparison with +unity6 installed: 59 packages, 1 differs, this one (`raw/stackcmp-on-unity6.txt`). The test
  machine was returned to the published +unity5 afterwards: 0 differ (`raw/back-to-unity5.txt`).
