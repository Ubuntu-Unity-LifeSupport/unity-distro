# UNITY-20261223-005: folders open in the wrong application

Package: unity-session 49.4+unity15. Machine: target-desktop-2, 2026-12-28. State: reproduced, built (49.4+unity16); the rows with the built package are owed. Verifier, paper part: pass with notes, 2026-12-28.
Reports: [LP #2175445](https://bugs.launchpad.net/bugs/2175445) (ulf-zibis, 2026-11-20: the same remedy; part of the cause named there, a fallback to GNOME's list, does not apply, since GLib does not read that list for our session),
[ubuntu-unity issue 126](https://gitlab.com/ubuntu-unity/issue-tracker/-/work_items/126) (2021).

**What a person sees.** After EasyTAG or VS Code is installed, "open folder" of other programs starts that program and not the file manager.

**Cause.** The default for a file type comes from `<desktop>-mimeapps.list`, then from the first program in `mimeinfo.cache`. Our session's names are Unity, Unity7 and ubuntu; no list for them names
a program for folders (`ubuntu-mimeapps.list` of gnome-session-common has no such entry in 26.04). The only list on the test machine is Cinnamon's. So the default for `inode/directory` is the first name in the cache: `easytag.desktop;nemo.desktop;`.

**Existing fix.** None: Ubuntu 26.04 and 26.10 have the same unity-session 49.4, and no package in 26.04 has a `unity-mimeapps.list` (packages.ubuntu.com, 2026-12-28).

**Change.** `unity-mimeapps.list` in /usr/share/applications with one entry, `inode/directory=nemo.desktop`. Not the longer lists of others: they prefer programs we do not install.

**Rows** (`xdg-mime query default` and `gio mime` agree in each; the list was put in place by hand, the package is not built yet):

| Case | Folders open in |
|---|---|
| before, EasyTAG not installed | Nemo |
| before, EasyTAG installed | **EasyTAG** |
| with the list | Nemo |
| with the list, the person chose EasyTAG | EasyTAG |
| with the list, Nemo's desktop file missing | EasyTAG, as today |
| with the list, in Cinnamon | Nemo (its own list) |
| with the list, in Xfce | EasyTAG, as today |

**What changes for whom.** A program chosen as the default is kept. Whoever installed Nautilus and gets it today only because it is first in the cache gets Nemo, until Nautilus is chosen.

**To do with the built package:**

- the file is installed; upgrade and removal; the first three rows again
- no restart: with +unity15 and EasyTAG, the running Dash, Nemo and one small GLib program answer EasyTAG; after the upgrade, without a logout, the same processes answer Nemo. Otherwise the sentence leaves the changelog
- EasyTAG only under `[Added Associations]`; Nemo under `[Removed Associations]`; before and after
- Nautilus installed: nothing chosen, then chosen
- gnome-session-common installed
- a choice made with `xdg-mime default`; a list in /etc/xdg
- VS Code, or its name leaves the changelog
- "open folder" from another program, and a folder opened from the Dash
