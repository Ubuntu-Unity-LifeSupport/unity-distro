# UNITY-20261223-005: folders open in the wrong application

Package: unity-session 49.4+unity16 (on the published +unity15). Machine: target-desktop-2, 2026-12-28. State: published 2026-12-28 15:59:19Z.
Reports: [LP #2175445](https://bugs.launchpad.net/bugs/2175445) (ulf-zibis, 2026-11-20: the same remedy; part of the cause named there, a fallback to GNOME's list, does not apply, since GLib does not read that list for our session),
[ubuntu-unity issue 126](https://gitlab.com/ubuntu-unity/issue-tracker/-/work_items/126) (2021).

**What a person sees.** After EasyTAG is installed (the report names VS Code, which we have not tried), "open folder" of other programs starts that program and not the file manager.

**Cause.** The default for a file type comes from `<desktop>-mimeapps.list`, then from the first program in `mimeinfo.cache`. Our session's names are Unity, Unity7 and ubuntu; no list for them names
a program for folders (`ubuntu-mimeapps.list` of gnome-session-common has no such entry in 26.04). The only list on the test machine is Cinnamon's. So the default for `inode/directory` is the first name in the cache: `easytag.desktop;nemo.desktop;`.

**Existing fix.** None: Ubuntu 26.04 and 26.10 have the same unity-session 49.4, and no package in 26.04 has a `unity-mimeapps.list` (packages.ubuntu.com, 2026-12-28).

**Change.** `unity-mimeapps.list` in /usr/share/applications with one entry, `inode/directory=nemo.desktop`. Not the longer lists of others: they prefer programs we do not install.

**Rows.** Full record: [gate/target-test.txt](gate/target-test.txt).

| Case, EasyTAG installed | +unity15 | +unity16 |
|---|---|---|
| nothing chosen: `gio mime`, `xdg-mime` | EasyTAG | Nemo |
| a folder opened by another program (`gio open`) | EasyTAG | Nemo |
| a folder opened from the Dash, the same compiz before and after the upgrade | EasyTAG | Nemo |
| a program that kept running over the upgrade | EasyTAG | Nemo, no restart |
| EasyTAG chosen as default, in the person's file or with `xdg-mime default` | not run | EasyTAG |
| a list in /etc/xdg naming EasyTAG | not run | EasyTAG |
| EasyTAG only under `[Added Associations]` | not run | Nemo |
| Nemo under `[Removed Associations]` | not run | Nemo |
| Nautilus installed, nothing chosen / chosen | not run | Nemo / Nautilus |
| gnome-session-common installed (`ubuntu-mimeapps.list`) | not run | Nemo |
| a program told it runs in Cinnamon / Xfce / GNOME (`XDG_CURRENT_DESKTOP`) | not run | Nemo (Cinnamon's own list) / EasyTAG / Nautilus |
| Nemo's desktop file missing | not run | EasyTAG |

**What changes for whom.** A program chosen as the default is kept. Three groups notice the change:

- Whoever got used to a program that took over folders without being chosen gets Nemo again, until that program is chosen. The cache is sorted by name, so these are programs whose desktop file sorts before `nemo.desktop`; Nautilus
  (`org.gnome.Nautilus.desktop`) is not one of them and was never first.
- Whoever has another program only among the added associations, not as the default, gets Nemo.
- Whoever removed Nemo from the list of programs for folders still gets Nemo as the default, unless another one is chosen. GLib does not look at removed associations for a default.

**Not covered.** VS Code; a removal of unity-session (it takes the session with it; going back to +unity15 removes the file). A mouse click on a folder in the Dash could not be tested: the test tool's clicks had no
effect in the Dash, on files neither; the row was run with the keyboard.

## Publication

- Database backup: `/home/claude/backups/UNITY-20261223-005-20261228T155513Z`, 14 files, complete, equal to live; list sha256 `9eab3bb03f03cb29e842e0ec04e38cf46e8ca1be362280f5ffddd71ce39477e4`.
- Snapshot `unity-resolute-20261223-005`: the live `unity-resolute-20261228-002` plus the source and the one .deb of +unity16, nothing removed or changed (gate/snapshot-diff.txt); pool files equal the manifest (gate/pool-check.txt).
- New binary names against the live publication: none.
- Published 2026-12-28 15:59:19Z; checked on the test machine from our repository: gate/target-verification.txt.
