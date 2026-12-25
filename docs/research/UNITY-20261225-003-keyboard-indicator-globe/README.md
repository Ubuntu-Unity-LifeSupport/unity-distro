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
  theme's icon (`raw/control-c1-unity5.txt`, `pictures/panel-yaru-vs-adwaita.png`).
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
   a theme without these icons. If the drawing is not possible, the theme's icon is still used.
2. **The drawing takes the colour of the panel's text from the GTK theme** (commit 6809e8d), with the style path and
   classes Unity's panel uses for its items, instead of a fixed mid grey that was dim on the dark panel and hard to
   read on a light one (`pictures/panel-grey-vs-theme-colour.png`, `menu-grey-vs-theme-colour.png`: grey left).

If Yaru ever ships real layout icons, they are used; if it drops the links, the indicator draws as it does now.

## Before and after (`raw/control-c1-unity5.txt`, `raw/after-c3-y3-gate-build.txt`)

What the indicator exports as its panel icon, read from the session bus, with the layouts us, ru, gb:

| Icon theme | +unity5 | +unity6 |
|---|---|---|
| the default (Yaru: links to a globe) | theme name for all three | drawn for all three |
| Adwaita (no such names) | drawn | drawn |
| ubuntu-mono-dark (real letter files) | theme name | theme name |
| test theme: En-1 a real file | theme name | theme name |
| test theme: En-2 a link to the En-1 file | theme name | theme name |
| test theme: Ru a link to a generic picture | theme name | drawn |

Pictures in a fresh session, dark and light theme: the panel shows En with subscript 1, Ru, En with subscript 2, and
each row of the layout menu has its own icon (`pictures/panel-before-unity5-after-unity6.png`,
`menu-before-unity5-after-unity6.png`, right halves).

## The drawing path, many times

A patch in the Gentoo overlay says the indicator's drawing code crashes there. Not seen here, on either version, with
an icon theme that makes the indicator draw: 60 icon theme changes, 30 edits of the layout list, 20 GTK theme
changes and 10 restarts of the service; same process until the restarts, systemd counted no restart, no core dump,
no warning line; the indicator's memory 39.7 to 42.8 MB throughout, the panel service 48.3 and 48.5 MB and compiz 177.3
and 177.5 MB before and after on +unity6 (`raw/many-y2-unpatched.txt`, `raw/after-c3-y3-gate-build.txt`). A first
row, `raw/many-y1-unpatched.txt`, changed only the current layout 100 times, which does not draw again (the icon is
kept per layout); it shows only that switching is harmless.

## Upgrade in a running session

After the package is installed the running indicator keeps the globe; after a restart of its service the panel shows
the drawn name, without a new login (`raw/upgrade-in-session.txt`, `pictures/panel-upgrade-in-session.png`). A new
login shows it as well (`pictures/panel-after-new-login-unity6.png`).

Once, with the first test build, the indicator was missing from the panel after its service had been restarted,
until the next login. It did not happen again: twelve restarts in a row on +unity5 (`raw/restarts-rp-unity5.txt`,
`pictures/panel-restarts-unity5.png`), the restart after the upgrade above, and ten restarts in the many-times row,
after which the pictures show the indicator. Not explained.

## Limits

- **Scaled panel.** The drawing is a fixed image of 22 pixels. At Unity's interface scale 2 it is stretched: readable,
  but softer than the theme icons beside it (`pictures/scale2-theme-colour-host-screenshot.png`).
- The drawn icon is a filled box, heavier than the outline icons beside it (the letter icons of ubuntu-mono are
  filled boxes too).
- The same drawing is used on the panel and in the menu rows; a theme whose panel and menus have opposite text
  colours would get the panel's colour in the menu. Not the case under Yaru-dark or Yaru.
- The package's build test (`indicator-keyboard-test`, 12 cases, passes) starts the service without `--use-gtk` and
  does not reach the icon choice or the drawing. The evidence is the rows on the test machine.
- Not tested: real hardware; input method engines with their own icons; the greeter (it does not use this indicator
  here); other GTK themes than Yaru-dark and Yaru.

## The build and the test machine

- Built from f5541a2 (commits a8f7b8b, 9824e77, 6809e8d, f5541a2 on 308699d); binaries indicator-keyboard and
  indicator-keyboard-dbgsym, both names already published. Two earlier test builds were made for the pictures.
- Smoke check before the upgrade and on +unity6 in a fresh session: equal except two short-lived image loader
  processes in the second (`raw/smoke-before.txt`, `raw/smoke-after-unity6.txt`).
- The test machine was returned to the published +unity5 afterwards (`raw/back-to-unity5.txt`; stack comparison 59
  packages, 0 differ).
