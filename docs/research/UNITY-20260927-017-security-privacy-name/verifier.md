# Adversarial Verifier

It read files and packages and operated no machine.

## Round 1, build d44a6f6 (not released)

**INCOMPLETE**

The package does what it says, and the main defect has rows that fail before and pass after. But one "before" number has no raw evidence, and by reading there is a possible resize loop on stacked monitors. Neither needs a rebuild unless you decide to fix finding 2.

Card = `docs/research/UNITY-20260927-017-security-privacy-name/README.md`.

## Findings, by weight

1. **The "before" value for 1280x800 is not in the raw data.**
   - The card row "1280x800, ru: the window ends at | 861" cites `raw/size-before.txt`. That file holds only 1366x768, 1360x768 and 1920x1080.
   - The Change 3 sentence "On a screen of 800 or 768 lines the published window ended at line 861" has the same gap.
   - Picture 1 shows the cut at 1280x800, but it is the first +unity9 build, not +unity8.
   - Either run `size9.sh 1280x800 ru` on +unity8 and keep the output, or write "not measured at 1280x800; 861 at 1366x768".

2. **Possible endless resizing with one monitor above another (by reading, not run).** `shell/gnome-control-center.c:1136-1140`.
   - Every configure event picks the monitor holding most of the window, then sets the height from that monitor.
   - Example: 1080 lines above, 768 below, Russian heights 867 and 705. With about 353 to 433 lines of the window on the upper screen, the tall window counts as "lower" and shrinks. The short one then counts as "upper" and grows again.
   - Before this change, height depended on the monitor only through the small-screen mode.
   - Smallest step: replace "a second monitor" under "Not tested" with "a second monitor; with a lower screen below a higher one the window may change its height again and again while it lies across both (by reading)". Better: test it, or fix it.

3. **Wrong word.** Row "Page opened from the overview and back": "the height is 799 again". 799 is the line where the window ends; the height is 737. Write "the window ends at 799 again". The card admits the numbers were not kept; picture 6 agrees by eye.

4. **Russian "Appearance" did not change on screen.**
   - `raw/names-before.txt` already has "Оформление" for ru on +unity8. Only Ukrainian changed ("Appearance" to "Вигляд").
   - Card, Change 1: after "the word for France" add "(on screen only Ukrainian changes; Russian was right already)".
   - Changelog lines 8-9, "Russian and Ukrainian: ... the word "Appearance"", are true of the catalogue but suggest a visible Russian change.

5. **The size files are trimmed and not tied to a version.**
   - `geo9.py` also prints rows, column counts and "BELOW THE SCREEN"; those lines are missing from both size files. "Still seven columns" therefore rests on the pictures alone.
   - Neither file has a time or package version, and `size-before.txt` starts with a stray "2".
   - Keep the full output, or say it was cut.

6. **English users are affected too, and the card does not say so.** The height limit applies to every language. The English row covers names only, and no English size was measured. Add to "Not tested": "the window size in English".

7. **Screens of 900 lines (calculated, not run).** The limit is 750. The Russian overview now needs 782, so 1440x900 and 1600x900 should get a scroll bar; before, 746 fitted. About 32 lines would be hidden, which picture 8 suggests are blank. Add to "Not tested".

8. **Statements without raw evidence.**
   - Cause: "no translated names", "no package has, in any language".
   - To know: what the Launcher and the Dash show. Picture 9 proves only the panel and Alt+Tab.
   - To know: "as before" for "Універсальний доступ", and "also with the language pack" for the two English names.
   - Add the output, or mark them "seen, not kept".

9. **Small.**
   - `tests/end9.sh:5` pipes the install output through `grep -v light-locker` without a reason, though `inst9.sh` prints nothing of the kind. Remove it or explain it.
   - `docs/PATCHES.md` has no +unity9 row yet, `gate/` is empty, and the card is not committed.

## Checked and found good

- **C code:**
  - Memory handling is right. `_()` returns static or the same text, and the list store copies it. The split and join are freed; an empty name stays empty; NULL returns earlier.
  - Monitor -1 skips the limit. The monitor number is refreshed before use on a monitor change.
  - Small-screen mode still uses 400. A negative height would need a screen under 150 lines, which is already small-screen mode.
  - A page opened directly takes the other branch, which did not change.
  - The search function never frees `description`; that leak is older than this change.
- **Double translation:** I scanned all `po/*.po` for about 55 page names and descriptions. No translated name is itself a msgid with another translation.
- **ru.po and uk.po:** `msgfmt -c` is clean, with no duplicates, and the new entries are not fuzzy. "Appearance" and the Sharing description each have one user, the page's desktop file. The build log installs both catalogues.
- **The .debs, +unity8 against +unity9:**
  - File lists, modes and owners are the same. There are no maintainer script differences. Dependencies are the same, except the -dev package's exact version.
  - Code differs only in `usr/bin/unity-control-center`. All other libraries, panels and `bluetooth-wizard` have the same code and read-only data.
  - Both catalogues gain exactly four entries.
  - The rest is build noise: version, md5sums, changelogs, the man page date, and one PNG with the same pixels.
  - Hashes match the manifest and `raw/inst9.txt`. The one package-specific lintian error is the same as in +unity8.
- **Fails before, passes after:** the search for "конф" and for the whole words, the page title, and the 1366x768 window end (861 to 767).
- **Pictures:** all nine opened; they support the rows that cite them, apart from the points above.
- **Version and changelog:** +unity9 is above +unity8 and the base, and below +unity10 and ubuntu14. The changelog only adds lines, and is true apart from finding 4.
- **Private words:** no names, quoted letters or hints at locks in the card, commits or changelog. The scripts contain the test VM user and its password, as 44 tracked test scripts already do.

## What a person loses

- At 768 or 800 lines, the icons of the last group are out of sight until one scrolls. The card says so for 1280x800 only; `raw/size-after.txt` shows a scroll bar at 1366x768 too.
- At 900 lines, probably a needless scroll bar in Russian.
- Nothing else found.

## Not checked

- Anything on a running system, including finding 2.
- Whether the Ubuntu language packs of other languages behave like our `po` files.
- Names of pages from other packages, beyond the likely ones I guessed.
- The desktop file of activity-log-manager itself.
- Scaled screens and right-to-left languages.

No command was refused. My scratch files are in `/tmp/claude-1000/-home-claude/d31cb586-8594-4ec3-b37b-c4e4bf6e105b/scratchpad/ver-ucc9`.

## Round 2, build a42a51e

**INCOMPLETE**: only text is left. The code, build and .debs pass; I found nothing that needs a new build.

## 1. New height function: good (by reading)
- **No monitors:** the loop is skipped and there is no limit, as in +unity8.
- **NULL screen:** cannot happen for this toplevel window.
- **Before the window is realized:** it does not use the window's place or monitor number, so an early call is safe.
- **Small-screen mode:** still sets 400 and ignores the limit.
- **Circle:** the one I reported is gone. A change of monitors still recalculates the height. The maximize switch at 650 lines still depends on the window's monitor, but that is old code.

## 2. Build and .debs: good
- The manifest names `a42a51e` and its tree, and all hashes match. The source archive equals `git archive a42a51e`, file for file.
- Against +unity8 the same files differ as in round 1, and code still differs only in `usr/bin/unity-control-center`. The one extra difference is Installed-Size, 11139 to 11143.
- The installed hashes in the raw files and `gate/target-test.txt` are those of this build.

## 3. Changelog: good
It is true and only adds lines.

## 4. Sentences to change
`README.md` is the card.

1. **English on low screens, the most important one.**
   - Card, Change 3: "so the names in the last row could not be read" is given for Russian and English. Measured from picture 8, names end about 36 lines above the window's end. So English at 1280x800 (819) was readable, and at 1366x768 (807) nearly all of it was.
   - English now hides about 42 and 74 lines, so an English user has to scroll for names that could be read before. That is a small loss.
   - Change 3: write "so in Russian the names in the last row could not be read".
   - To know, fourth point: after "until one scrolls" add "; in English they could be read before, at least at 1280x800 (calculated)".
   - `docs/PATCHES.md`, last row: "and the last names could not be read" → "and in Russian the last names could not be read".
   - `gate/target-test.txt`: "English unchanged" → "English names unchanged".
2. **`gate/peer-ack.txt`, line 1:** "about 04:56Z" cannot be right for `a42a51e`, which was committed at 05:37Z; the height commit is from 05:01Z. Give the real time, or say which commit B read and when B saw the later ones.
3. **Crashes.** Picture 10 (06:57 local time) shows the dialog "Обнаружена ошибка в системной программе". The two crashes named in the card came later, at 07:06 and 07:37. Say what that report was, or write "a third, earlier report is in picture 10, not looked into".
4. **Ambiance:** "Five more starts: there each time, once two to three seconds later than else."
   - In the fourth start the window was missing at the 2 s look and there at the 4 s look. It ended at 743, not 767.
   - Write: "there each time; once not yet at the first look, and then 24 lines higher (743)".
5. **GTK assertions.** `raw/ambiance-five-starts.txt` has seven failed GTK/GObject assertions from unity-control-center, pid 136559, at 07:58, during the page-and-back row. The card is silent. Add a sentence, and say whether +unity8 prints them too. I see no path to them from this change.
6. **To know, first point:** "all raw files but `ukrainian-language-pack.txt` are of the released build" is wrong. The "before" files are of +unity8, and `with-120-points.txt` is of the third build. Write "all files with +unity9 but `ukrainian-language-pack.txt` and `with-120-points.txt`".
7. **What a person sees:** "In a Russian or Ukrainian session every page ... but one" is not true for Ukrainian. "Appearance", "Time & Date" and "Software & Updates" were English too. Write "In a Russian session every page ...; in a Ukrainian one it is one of four". I missed this in round 1.
8. **Language pack row:** "removed again" lost its evidence when `back-and-forward.txt` was replaced. Restore the earlier "Purg" lines.
9. **Cause:** "that its source does not have either" is not in `raw/desktop-file.txt`. Add the output, or write "seen, not kept".
10. **`raw/size-before.txt`, lines 1-3:** these show a login greeter on tty8 and the user's session idle. Say whether the login screen was in front during these rows. Round 1's raw file and picture 1 agree with the numbers, so I do not doubt them.

## 5. Findings of round 1

| Round 1 | State |
|---|---|
| 1. 1280x800 before | closed, 861 measured on +unity8 |
| 2. resize loop | closed in code by reading; the card says two monitors were not tested |
| 3. "height 799" | closed, with raw numbers |
| 4. Russian "Appearance" | closed in card and changelog |
| 5. size files | version and time added; the cell rows are still cut, so "seven columns" rests on pictures, which is enough |
| 6. English sizes | measured; text open, see item 1 |
| 7. 900 lines | closed, measured |
| 8. unproved statements | closed except item 9 |
| 9. small points | filter and PATCHES entry closed; the card is still not committed |

I opened pictures 6 and 10. Picture 6 fits its row. In picture 10 the title shows no hyphen or box. I found no private words in the new files, apart from the test VM user and password as before.

## Not checked
- Anything on a running system or with two monitors.
- The "62 packages as published" sentence in `gate/target-test.txt`, which has no raw file here.
- What B actually read.

No command was refused.

## Round 3, texts

**PASS**

Source head `a42a51e` and the main .deb's hash are unchanged, and no file in `build-gate` is newer than round 2. All ten text points of round 2 are closed in the card, `gate/target-test.txt`, `gate/peer-ack.txt`, `docs/PATCHES.md` and the raw files. `raw/assertions-before-and-after.txt` shows the same eight assertions with +unity8 and +unity9. The Purg lines are restored and labelled.

Two small remarks, neither blocks the release:
- **Assertions:** `raw/ambiance-five-starts.txt` also has two failed `gtk_widget_get_scale_factor` assertions at 07:58:31, in the same process, about ten seconds after going back. The comparison with +unity8 did not produce them in either version, so they are not explained. If you want it complete, add to the card after "the same eight with +unity8": "; two more, of `gtk_widget_get_scale_factor`, were seen once with +unity9 and not again".
- **Crash files:** "no crash file was newer than 00:36 local time then" has no raw file. Add "(seen, not kept)".

**What a person loses:**
- In English at 1280x800, the names of the last group now need scrolling.
- Beside a low laptop screen, the overview also scrolls on a large monitor.

The card says both.

**Not checked:**
- Two monitors, or anything on a running system; the code was checked by reading.
- What B actually read, and the times in B's record.
- The "62 packages as published" statement, which has no raw file here.

The card and the PATCHES entry were still uncommitted when I looked in round 2; I did not check that again. No command was refused.
