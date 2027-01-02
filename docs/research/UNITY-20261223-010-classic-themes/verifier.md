# Adversarial Verifier, both new packages

One review for unity-indicator-appearance (A, UNITY-20261229-002) and unity-tweak-tool (B, UNITY-20261223-010), 2 January 2027. It read files and packages and operated no machine.

## Round 1

**Verdict A (unity-indicator-appearance 1.2build1+unity1): INCOMPLETE. The package is sound; the card is not.**
**Verdict B (unity-tweak-tool 0.0.7+-0ubuntu12+unity1): INCOMPLETE. The package is sound; the evidence and card have gaps.**

I found no reason to rebuild either package. No hook or permission refused anything.

## A. unity-indicator-appearance

**Package**
- The .deb holds exactly the change. The Delay line is gone from the autostart entry, and one `connect('changed::icon-theme')` is added at line 32 of the program. Otherwise only version, changelog and md5sums differ.
- File names, modes and conffiles are the same, and there are no maintainer scripts. The sha256 of the .deb matches the manifest and `.changes`.
- The installed program `b563d3e6…` equals the one in the .deb.

**Cause 1 (the order of the themes): proven.** Row C fails before (`brush1.txt`, 3 of 3 NOT SHOWN) and passes after (`package-rows.txt`, 3 of 3 shown). Rows A, B and D pass with the old program too, so they prove nothing about the repair.

**Findings, by weight**
1. **The "before" row for the crash is not in the card.** README:20 says nobody restarts it and points to UNITY-20261229-011, which has no card in `docs/research`. The record exists only in the private `~/work/a/1229-011/run1.txt`, lines 6-7 ("NOBODY in 40 s", once). Without it, fault 2 has an after but no before. Copy those lines in.
2. **README:50 is wrong: "as the page Startup Applications writes it".**
   - `pkgrows.sh` step 5 writes a full copy of the entry plus `Hidden=true`. The page writes a small file, no copy, with `Hidden=true` and `X-Unity-Autostart-Off=true` (UNITY-20261223-012 README:16).
   - The result should be the same, since systemd's generator knows `Hidden`. But the page's own file was not tried here. Correct the sentence or run the row.
3. **"Comes back after a crash" holds only for death by signal.** Our drop-in also has `RestartPreventExitStatus=1` (PATCHES.md:633). An uncaught Python error ends with status 1 and is not restarted. This is no loss against today, but neither card nor changelog says so. It is also the likely reason for "not started again" at logout (README:29), which the card does not explain and which was seen once.
4. **Before and after ran on different stacks.** Before: unity +unity35, a test package. After: the published stack. README:10 states the first, but the table compares them without a word. The code explains the result, so the risk is small.
5. **Sentences without a raw file:**
   - README:6, "or until the next login".
   - The stack comparison: its tool is not in the card or in the repository by the names I tried.
   - The scripts call `s.sh`, which is in other cards but not here or named here. `programs-*.txt` come from `scripts/smoke.sh`, also not named.

**What a person can lose**
- **Two instances:** not seen. One process 5 s after the upgrade and one after the new login. The old program runs on until the next login, so the repair works only from then; the card should say that.
- **Only one theme is Yaru:** it now hides at once, shown in C1 to C3.
- **Endless restarts:** not run. Status 1 is never restarted. Immediate death by signal should stop at systemd's limit (5 starts in 10 s, recorded for another unit here). A program that dies every 3 s or so would be restarted without end.
- **Own copy of the old entry in `~/.config/autostart`:** it keeps the Delay line, so that person does not get the crash repair. Not in the card.
- **Entry with only `X-GNOME-Autostart-enabled=false`:** systemd's generator does not know this key. cinnamon-session +unity13 handles it (PATCHES.md:724). Not run for this entry.
- **Other desktops:** `OnlyShowIn=Unity` is unchanged.

## B. unity-tweak-tool

**Package**
- The .deb holds the one word in `theme.py:58`, version, changelog, nine PNG files with other bytes, and `|| true` after `py3compile` in the postinst. Names and modes are the same.
- The sha256 matches the manifest; the installed `theme.py` `d8b37a5c…` equals the one in the .deb.
- I applied both rules to `themes-folders.txt` (37 folders). The old rule gives Yaru and Yaru-dark; the new one adds exactly Ambiance and Radiance.

**Findings, by weight**
1. **No row shows the old program failing.** The card has no picture or output of the list in 0.0.7+-0ubuntu12. The cause follows firmly from code and folders, but "lists only Yaru and Yaru-dark" (README:3) was looked at, not recorded. One picture of the old version closes this.
2. **An unrecorded step in the rows.** In `package-rows.txt` the icons go from `Yaru-purple` to `Yaru-purple-dark` twice: before Radiance is chosen and before "Restore defaults". That button resets only the two window settings (`theme.py:229-232`), and no recorded step explains the change. So p12 must not be read as the button resetting the icons. Name the step.
3. **The LibreOffice fault is understated (README:31).** In p4 about half of the two toolbars is nearly invisible, including Bold, Italic, alignment and undo. Anyone who goes from the default to Ambiance by one click gets this. p6 shows the same with light Yaru, so it is not new, but it deserves a plain sentence to the person who decides the release.
4. **Sentences without a raw file:**
   - README:3, System Settings has a fixed list of two.
   - README:9-11, the clicks and "Restore defaults" before the package.
   - README:14, GTK 4 seen with Mines.
   - README:34, "unlocked with the password": the pictures show only the locked screen. Later rows in the same session suggest it was unlocked.
   - README:26, "from a newer dh-python" and who presses the pictures: inference, not marked as such.
   - `kb.py`, `mouse.py` and `s.sh` are used but are not in the card.

**What a person can lose**
- **Theme in `~/.themes` without gtk-2.0:** now listed if it has gtk-3.0 and metacity-1. Old GTK 2 programs would not follow it. Not run, and the card says so.
- **Window theme follows the GTK theme:** yes, as before. Opening the page writes nothing, because `refresh()` runs before the signals are connected (`skeletonpage.py`, `add_page`, then `register`).
- **Present theme not in the list, or an empty list:** at opening the KeyError is caught and nothing is selected. If the theme changes to an unlisted one while the tool is open and a "default" button is pressed, the handler gets no row and should raise a TypeError (`theme.py:197-200`). That fault is old, and rarer now. From reading only, not run.

**The pictures (all 14 opened)**

| Picture | Shows what is claimed? |
|---|---|
| ambiance, radiance | Yes. The list marks Ambiance in both, as the card says |
| p1 | Yes: four themes, Ambiance marked, no brush. A tooltip covers two names on the left; the right column shows them |
| p2, p8 | Yes: panel, launcher, frame and Files in the theme |
| p3, p9 | Yes, readable. p3 is an empty tab, p9 the page about the restored session |
| p4 | Yes, and worse than "some icons". A tip window covers part of the page |
| p6 | Yes, the same fault, somewhat stronger; brush there |
| p7, p10 | Yes, all icons clear |
| p5, p11 | Locked screen yes; unlocking no |
| p12 | Yes: four themes, Yaru-dark in both columns, brush there |

Radiance chosen by a click has no picture of its own, only the raw line; the card says so.

## Both
- **Versions:** each +unity1 is above Ubuntu's present version and below build2, build1.1 and 1.3 (A), and below 0ubuntu12.1 and 0ubuntu13 (B). An Ubuntu update would therefore replace ours and drop the repair.
- **Upgrade and way back:** both recorded, 0 removed each time, `dpkg -V` silent.
- **Private words:** no quoted letters and no hints at locks. The scripts hold the test machine's password and user name, as 39 tracked files already do. p5 and p11 show the machine name and a second test account, `t005b`. Commits and changelogs carry the project's usual public name and address.

## Not checked
- Nothing was run on a machine: no ssh, build or network. Behaviour comes from the raw files and the code.
- Lintian: I read only the summaries (successful, warnings only).
- Ubuntu's present version on the network, LP 2012825 and issue 193.
- The PNG comparison: I read the output but did not repeat it.

## Round 2, after the findings were worked in

**Verdict A (unity-indicator-appearance 1.2build1+unity1): PASS**
**Verdict B (unity-tweak-tool 0.0.7+-0ubuntu12+unity1): PASS**

Both .debs are the same as in round 1 (`037bc98f…` and `14f38a8f…`), and both hashes match the gate files. All my findings from round 1 are closed. What is left is wording. I would change B1 before the release decision, because that is the file people read for it.

## A
- **Crash, before:** `raw/crash-before.txt` has the two lines of the original record, and `tests/end.py` fits them. Together with the two returns after 1.3 and 1.4 s, fault 2 now has a row that fails before and passes after. The "before" was seen once, and the card says so.
- **Switched off by the page:** the file in `offrow.sh` has the form that the card of UNITY-20261223-012 describes. Result: no program, unit not found; there again once the file is removed. The page itself was not clicked.
- **Panel and shell restarted:** the brush keeps process 47949 throughout and is shown each time.
- **Programs after a login:** update-notifier is there. Only the brush's unit and the picture helpers differ.
- **"To know" and the two stacks:** correct, and "not run" or "by reading" is marked where it applies.

Wording to change (none blocks):
1. `docs/PATCHES.md`, last row: "and it comes back by itself after a crash" → "and it comes back by itself after a crash by a signal (not after an exit with status 1)".
2. `README.md:55`: "the brush is there at once" → "the brush is there at the first look, 1 to 2 s later". `panelrow.sh` sleeps 1 or 2 s before it looks.
3. `README.md:43` and `gate/target-test.txt:1`: the time "02:49Z to 03:03Z" is that of the first rows. The raw files of the page row, the panel row and the fresh login carry no time. Add "three more rows later the same day", or their times. The gate file also does not list the panel row.

## B
- **p0:** shows what is claimed. Only Yaru and Yaru-dark are in the list, Yaru-dark is marked, and the brush is there. The version cannot be seen in the picture; the clock (03:00, 01:00Z) is before the package was built.
- **p13:** shows what is claimed. Mines has its own light look and its own buttons under Ambiance. The clock (03:02, 01:02Z) means this was the temporary copy, not the package. That makes no difference to the statement.
- **LibreOffice, icons set by command, "Restore defaults":** now correct, and they explain the jumps in `package-rows.txt`.
- **Unlocking:** the card now says honestly what the output holds and what it does not.
- **Helper scripts:** `s.sh`, `kb.py` and `mouse.py` are there.
- **PATCHES entry:** correct. Commit `6a2c03f` is the one with the patch.

Wording to change (none blocks):
1. `gate/target-test.txt:13`: "some icons hardly seen" → "about half of the two toolbars hardly seen (bold, italic, alignment, undo), met by one click from our dark default". The card says this now; the gate file still has the mild wording.
2. `README.md:14`: after `p13-ambiance-gtk4-mines.png` add "taken with the temporary copy, before the package".

## Both
- **Private words:** nothing new in the added files. `Not run` and `NOT TESTED` are honest. The cards, gate files and PATCHES entries are not committed yet.
- **Not checked:** I ran nothing on a machine. I did not check the source of unity-control-center for `themes_id` (B, `README.md:3`), nor the comparison tool for the 60 packages, which is outside the repository.
