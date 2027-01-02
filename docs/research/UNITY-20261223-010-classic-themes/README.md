# UNITY-20261223-010: Ambiance and Radiance cannot be chosen in Unity Tweak Tool

Ubuntu Unity installs Unity Tweak Tool and both classic themes (light-themes), but Appearance, Theme lists only Yaru and Yaru-dark (`pictures/p0-before-only-yaru.png`, version 0.0.7+-0ubuntu12). System Settings offers only these two as well (a fixed list, `themes_id` in cc-appearance-panel.c of unity-control-center), so the classic look cannot be had by mouse.

Cause: `UnityTweakTool/section/spaghetti/theme.py` lists a theme only if it has the folders `gtk-2.0`, `gtk-3.0` and `metacity-1`. light-themes 24.04-0ubuntu2 has no `gtk-2.0` any more.
Repair: do not ask for `gtk-2.0`, one word (`debian/patches/themes-without-gtk-2.patch`). Of the 37 folders in /usr/share/themes exactly two more are listed then: Ambiance and Radiance (`raw/themes-folders.txt`).

## Tried before a package
Test machine, 2 January 2027, a temporary copy of the program with that change (`tests/try.sh`):
- both themes are in the list; each chosen by a click: panel, launcher, window frames, the tool and Files change at once (`pictures/`; there the theme was switched by command, `tests/pic.sh`, so the list marks Ambiance in both);
- "Restore defaults" brings Yaru-dark back. These two rows were looked at, the scripts' output was not kept; they are repeated with the package below.

## To know
- GTK 4 programs keep their own look (Mines, `pictures/p13-ambiance-gtk4-mines.png`, taken with the temporary copy, before the package). Old GTK 2 programs have no Ambiance (by the missing folder, not tried).
- The icons stay those of Yaru until they are changed on the next page; the brush in the panel hides without Yaru, as it is meant to.

## Reports elsewhere
Issue 193 of the Ubuntu Unity team's tracker and a patch in an overlay for Gentoo (+23/-9) describe the same gap; known to us from our survey of 23 December 2026. Not used here. LP 2012825, read on 2 January 2027, wishes for Ambiance in System Settings; this change does not do that.

## Rows with the package
unity-tweak-tool 0.0.7+-0ubuntu12+unity1, source `570bec6`, built with sbuild (`build-gate/`). Test machine with the published stack (60 of 60 packages of ours as published, `raw/stack.txt`, read after the rows) and unity-indicator-appearance 1.2build1+unity1, 2 January 2027, 02:55Z to 03:04Z. `tests/uttrows.sh`, `raw/package-rows.txt`; the pictures
were taken from the VirtualBox host.

| Row | Result | Picture |
|---|---|---|
| The .deb against Ubuntu's | the one word in theme.py, changelog, version; 9 pictures with the same points but other bytes (probably pressed by Ubuntu's builders); `py3compile ... \|\| true` in the postinst, probably from a newer dh-python (`raw/deb-against-ubuntu.txt`, `raw/pictures-point-by-point.txt`) | |
| The list | Ambiance, Radiance, Yaru, Yaru-dark, no others | p1, p12 |
| Ambiance, Radiance chosen by a click | both themes set, the desktop changes at once | p1 (Ambiance) |
| New login | panel, launcher, window frames, Files in the theme | p2, p8 |
| Firefox | readable, follows the colours | p3, p9 |
| LibreOffice Writer with the default icons (dark Yaru) | **about half of the two toolbars is white on light and hardly seen: bold, italic, alignment, undo** | p4 |
| The same with light Yaru, which the tool has always offered | the same fault, a little stronger, so it is not new | p6 |
| LibreOffice with light icons (Yaru-purple) | all icons clear | p7, p10 |
| Locked | the login screen looks as ever; the password opened the session again (the next rows ran in it; the output has the console for Ambiance only) | p5, p11 |
| "Restore defaults" | Yaru-dark for windows and frames, the brush is there. It does not touch the icons: the tester had set them back by command before | p12 |
| Back to 0.0.7+-0ubuntu12 and forward again | nothing removed, `dpkg -V` silent (`raw/back-and-forward.txt`) | |
| Programs of the session | after a fresh login with both new packages as before, update-notifier too; see the card of UNITY-20261229-002 (`raw/programs-before.txt`, `raw/programs-after-a-login.txt`) | |

The tester set the icons between the rows by command: back to the default before Radiance was chosen and before "Restore defaults", to Yaru-purple for p7 and p10.

To know about LibreOffice: whoever goes from our dark default to Ambiance, Radiance or light Yaru with one click meets this. It takes the dark or light set by the icon theme. The tool changes windows and icons on two pages; whoever leaves a dark theme should change the icons too (Icons, for example Yaru-purple). The brush menu changes both together.

Not run: a theme of the person's own in ~/.themes (one without gtk-2.0 is listed now too); a change to a theme outside the list while the tool is open (by reading an old fault of the tool, rarer now); the login screen after a restart of the machine (only after a lock); Firefox showed its page about a restored session because the tester had ended it.
