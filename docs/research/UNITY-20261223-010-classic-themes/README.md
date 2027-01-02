# UNITY-20261223-010: Ambiance and Radiance cannot be chosen in Unity Tweak Tool

Ubuntu Unity installs Unity Tweak Tool and both classic themes (light-themes), but Appearance, Theme lists only Yaru and Yaru-dark. System Settings offers only these two as well (a fixed list), so the classic look cannot be had by mouse.

Cause: `UnityTweakTool/section/spaghetti/theme.py` lists a theme only if it has the folders `gtk-2.0`, `gtk-3.0` and `metacity-1`. light-themes 24.04-0ubuntu2 has no `gtk-2.0` any more.
Repair: do not ask for `gtk-2.0`, one word (`debian/patches/themes-without-gtk-2.patch`). Of the 37 folders in /usr/share/themes exactly two more are listed then: Ambiance and Radiance (`raw/themes-folders.txt`).

## Tried before a package
Test machine, 2 January 2027, a temporary copy of the program with that change (`tests/try.sh`):
- both themes are in the list; each chosen by a click: panel, launcher, window frames, the tool and Files change at once (`pictures/`; there the theme was switched by command, `tests/pic.sh`, so the list marks Ambiance in both);
- "Restore defaults" brings Yaru-dark back.

## To know
- GTK 4 programs keep their own look (seen with Mines). Old GTK 2 programs have no Ambiance (by the missing folder, not tried).
- The icons stay those of Yaru until they are changed on the next page; the brush in the panel hides without Yaru, as it is meant to.

## Reports elsewhere
Issue 193 of the Ubuntu Unity team's tracker and a patch in an overlay for Gentoo (+23/-9) describe the same gap; known to us from our survey of 23 December 2026. Not used here. LP 2012825, read on 2 January 2027, wishes for Ambiance in System Settings; this change does not do that.

## Rows with the package
Not run yet. Planned for Ambiance and Radiance: choice by click, new login, lock and login screen, LibreOffice, Firefox, back to Yaru with the brush still there; the list unchanged otherwise; upgrade from 0.0.7+-0ubuntu12 and the way back; programs of the session before and after.
