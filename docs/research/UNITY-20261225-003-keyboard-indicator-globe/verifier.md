# Verifier: UNITY-20261225-003

Round 1: INCOMPLETE (a real gap: no redraw on a GTK theme change; fixed in 12f6bea). Round 2: INCOMPLETE (records). Round 3: PASS. Review status REVIEWED: the verifier operated no VM; all rows from the test machine are the implementer's.

## Round 3

PASS

Adversarial Verifier, round 3, UNITY-20261225-003 (indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity6, package
commit 3b44ae1, .deb sha256 9590efdf305c3612ee834ce88b804b0edcfafc4557d8957fb4647c135eee5606). Review status: REVIEWED
(no VM, no ssh; the test-machine rows are the implementer's; I reproduced neither the failure nor the fix). Card at
worktree commit 0f1f51e. Written 2026-12-25 about 17:40 UTC. No command was refused by the hook. A PASS is a
verification result, not permission to publish.

Package and build unchanged since round 2: package HEAD 3b44ae1884383a8d6db198e67b80f07215061c49, worktree clean, the
card's build/ .deb hashes to 9590efdf...; rounds 1 and 2 stand for the code, the binary and the other rows.

## Findings

1. **Round 2 finding 1 (the brush): answered.** The loss is not from this change.
   - The same row on the published +unity5: raw/many-y5-unity5-with-panel-pictures.txt:1-7 (version +unity5 in
     line 1 and line 8, keyboard pid 175113, the session opened in raw/appearance-indicator-unity5.txt:6-7).
     pictures/panel-appearance-indicator-many-row-unity5.png: 19:30 brush present; 19:32 and 19:33 no brush; the
     globe in all three rows agrees with +unity5. Line 8: the appearance processes 175686 and 175724 are alive
     (304 s), so "while its process keeps running" holds; line 9 is the 45 s picture.
   - Back after a login, and the two single steps do not remove it:
     pictures/panel-appearance-indicator-unity5.png row 1 (19:27) no brush, old session
     (appearance-indicator-unity5.txt:1, processes 155908/155989 alive); row 2 (19:27) brush, new session (line 6);
     row 3 (19:28) brush after 20 GTK theme changes and 60 s (lines 7-8); row 4 (19:29) brush after one icon theme
     change and back and 30 s (lines 15-18).
   - The section's sentences match these lines, with one inexact number (remark b). "Which step does it was not
     narrowed down" is said. The return after a login is shown on +unity5 (the machine had been put back,
     back-to-unity5.txt:1, 17:22:50Z), not on +unity6; with the same loss on +unity5 that does not change the
     conclusion. The task number UNITY-20261222-015 for that indicator I did not check.
   - The empty reads of many-y2 lines 6-7: the repeated row has both reads (many-y5:6-7); the card now cites it.

2. **Round 2 finding 2 (changelog date): the card's statement is true; I no longer hold it as a finding.**
   `git log --format='%h %ai %ci' 308699d..3b44ae1`:
     3b44ae1  author 16:55:06 +0000  committer 16:55:55 +0000
     12f6bea  author 16:54:57 +0000  committer 16:55:51 +0000
     the four earlier commits: author = committer (16:01:16, 16:01:25, 16:18:08, 16:31:37).
   The trailer "Fri, 25 Dec 2026 16:55:06 +0000" is the author time of the changelog commit and is after the author
   time of the last code commit (16:54:57). Only the committer times are later (16:55:51, 16:55:55), which is what a
   reworded message and the replay of the commit after it leave. The card gives the three times and the reason
   (build section). In round 2 I compared with committer times only. Open remark, the coordinator's call: by
   committer time the entry is 45 s and 49 s older than its commits; by author time it is in order.

3. **Sentences named in round 2 without a raw line.**
   - Login screen: now only "not tested". Answered.
   - "no installed theme does": now "on the test machine only Yaru and Yaru-dark have links at all
     (raw/theme-links.txt)". The file covers four themes (two ubuntu-mono, Yaru, Yaru-dark); remark c.
   - Loader processes: "short-lived" is gone; the new clause "which the other smoke checks of the day sometimes have
     and sometimes lack" has no raw line in the card (the two smoke files there are one of each); remark d.

## Remarks (not blocking in my view)

a. Changelog date against committer times, as in finding 2.
b. Card, new section: "the brush was still missing ten minutes after the row on +unity6". The row ended by 17:22Z
   (after-gate2-n3-c4-y4.txt and the 19:22 picture) and the first row of the new picture is 17:27:06Z
   (appearance-indicator-unity5.txt:1): about five minutes. Ten minutes is the session's age (617 s).
c. "only Yaru and Yaru-dark have links at all" is shown for the four themes in theme-links.txt, not for every
   theme installed.
d. The clause about other smoke checks of the day has no file behind it in the card.
e. Still untested and said so in the card: GTK themes other than Yaru and Yaru-dark, input method engines with
   their own icons, the login screen, real hardware; the build test does not reach the changed code; the upgrade
   in a running session is shown on the first gate build only.
f. The appearance indicator's loss in the many-times row is a defect of the session in its own right (both
   versions); cause not narrowed.

## What I ran myself

- `git -C packages/indicator-keyboard log --format='%h %ai %ci %s' 308699d..3b44ae1` (output in finding 2),
  `rev-parse HEAD`, `status --short` (empty); `sed -n 16p debian/changelog`.
- `git diff --stat 568d4a5 0f1f51e` (README.md, two pictures, two raw files; 50 insertions, 7 deletions) and the
  README diff read in full.
- sha256sum of the card's build/ .deb: 9590efdf305c3612ee834ce88b804b0edcfafc4557d8957fb4647c135eee5606.
- Read raw/many-y5-unity5-with-panel-pictures.txt and raw/appearance-indicator-unity5.txt; opened
  pictures/panel-appearance-indicator-many-row-unity5.png and pictures/panel-appearance-indicator-unity5.png.

## Not checked

Anything on the test machine; the Vala-generated C; GTK internals; Unity's panel code at +unity27; the task board.

## Addition after worktree commit 62b58a6 (verdict unchanged: PASS)

- The new sentence matches pictures/panel-appearance-indicator-back-on-theme-switch.png, which I opened: row 1 dark panel, clock 18:44, no brush (bell, network, En1, sound, clock, power); rows 2 and 3 light panel, 18:44, brush present (En1, En2). So in that session the brush was missing right after the row and back within the same minute once both themes were light; "no script output was kept for that set" is said, so the version (first gate build) rests on the clock time and the drawn boxes only. The package is unchanged (HEAD 3b44ae1); the commit touches README.md and adds this one picture.
- This corrects my round 2 sentence "on the first gate build the same row (y3) did not lose it": it did, on the dark rows of the n1 set; I had looked at the light rows. Remark b stands and now applies to the new sentence as well ("ten minutes later" is about five minutes after the row, 17:22Z to 17:27:06Z). The changelog time: the coordinator's decision is noted; remark a is closed on my side.

## Round 2

INCOMPLETE

Adversarial Verifier, round 2, UNITY-20261225-003 (indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity6, package
commit 3b44ae1, build /srv/build/A-1225-003/out4). Review status: REVIEWED (no VM, no ssh; the test-machine rows are
the implementer's). Written 2026-12-25 about 17:35 UTC. Card = docs/research/UNITY-20261225-003-keyboard-indicator-globe/
README.md at worktree commit 568d4a5. No command was refused by the hook.

Round 1's reason for INCOMPLETE is answered: the redraw on a GTK theme change is in the code, in the binary and shown
in nine steps on the final build. Two new points keep the verdict at INCOMPLETE: one unexplained loss visible in the
card's own picture (finding 1) and one stated check that fails (finding 2). Everything else I checked holds.

## Findings

### A. Open

1. **The appearance indicator (the brush) is gone from the panel after the many-times row on the final build, and
   the card does not say so.** pictures/panel-after-many-times-row-unity6.png (clock 19:22, raw/after-gate2-n3-c4-y4.txt:33,
   pid 172301) starts at the bell; every other 800-pixel panel strip of the card has the brush to the left of the
   bell. The full screenshot it was cut from, ~/work/a/1225-003/pics/after-many-gate2.png (1280x800), shows the
   panel's indicators as bell, network, En1, sound, clock, power: no brush. It was still there in the n3 pictures
   at 19:18-19:19 (right halves of panel-before-unity5-after-unity6.png and menu-before-unity5-after-unity6.png), so
   it went during c4/y4 (after-gate2-n3-c4-y4.txt:5-29). raw/smoke-after-unity6.txt:1 (17:22:33Z) still lists
   `python3 /usr/bin/unity-indicator-appearance` as running and the smoke diff is otherwise clean, so smoke does not
   see it. On the first gate build the same row (y3) did not lose it: the n1 pictures taken after y3 show the brush.
   I cannot tell the cause from here: it may be the test itself (80 theme changes, a user theme, the key-driven
   "Switch theme" of gt.sh steps 5-6 two minutes earlier) or not. The new code touches only the keyboard indicator's
   own icons, so I have no mechanism to offer; but the card presents this picture as "the panel after the row" and
   an indicator the user had is not in it.
   Needed: a line saying whether the brush comes back (new login; restart of its process) and whether the same row
   on +unity5 loses it too, or a row showing it does not happen without the test's theme changes; and the sentence
   in the card.

2. **The changelog date is earlier than the last code commit.** debian/changelog trailer: "Fri, 25 Dec 2026
   16:55:06 +0000". Commit 12f6bea (the code) is 16:55:51Z and 3b44ae1 (the changelog) 16:55:55Z: the date is 45 s
   and 49 s earlier than its commits. It is UTC, it is the right day of the week, and it is before the build
   (17:07:47Z); in round 1 the date equalled its commit. Changing it means a new commit and a new build; that is
   C's decision, I only report that the check as stated does not hold.

### B. Round 1 findings against the new text

- R1-1 (no redraw on a GTK theme change): **answered.** Code: lib/main.vala:65-88 and 101-109. Row:
  raw/gate2-install-gt-t1.txt:10-19 on sha256 9590efdf... (line 3), in a session opened by a new login (lines 8-9,
  pid 155343, deleted mappings 0). GTK theme alone: 332 -> 353 bytes (lines 11-12) and back (13-14); icon theme
  alone: no change (15-17); the session's own switch twice: 353, 332 (18-19). The card's "332 and 353 bytes" is
  right. Picture panel-theme-steps-gate2.png, nine rows, clocks 19:17-19:18 = the run's 17:17-17:18Z: the box is
  white on rows 1, 4, 5, 6, 7, 9 (dark panel) and dark on rows 2, 3, 8 (light panel); it fits its panel in every
  row, also in rows 2, 4 and 6 where the theme's own icons do not. The gap itself is shown on the first gate build:
  panel-gtk-theme-only-first-gate-build.png row 2 (white box on the light panel) and row 4 (dark box on the dark
  panel); raw/gtk-theme-only-first-gate-build.txt:3 has 332 bytes after the GTK-only change (the line's start is
  cut mid-character; lines 4-5 carry no read, the picture does). Lines 9-12 of that file support "GTK theme first,
  icon theme second" for the session's switch.
- R1-2 (memory range): **answered.** +unity5: 42180-43196 kB = 42.2 to 43.2 MB, 39764 = 39.8 (many-y2:1-7).
  +unity6: 44384-45004 kB = 44.4 to 45.0; 39764 = 39.8; 41440 = 41.4; panel service 47952 -> 49160 = 48.0, 49.2;
  compiz 176832 -> 177548 = 176.8, 177.5 (after-gate2:1, 23-29, 32). All card numbers of the section are right.
  Counts 60/30/20/10, NRestarts 0, core dumps 0, empty journal filter: after-gate2:23-31. (The panel service grew
  1.2 MB over the row, 0.3 MB on the first gate build; one row each, no conclusion.)
- R1-3 (class `background`): **answered.** Added (source.vala:348), present in the binary; the card says "three
  classes" and that the unity source was read at +unity12; Limits has the line about a theme without panel rules.
- R1-4 (empty reads, panel service lines): **answered in the text**; "a read by hand a moment later was normal" has
  no raw line of its own (control-c1-unity5.txt:7-11, same pid 104985, is the nearest). The 12 "Could not activate"
  lines are now named.
- R1-5 (sentences with no raw line): stack comparison **answered** (raw/stackcmp-on-unity6.txt:1-2, 59/1;
  raw/back-to-unity5.txt:4, 59/0). Picture halves **answered**: right halves = n3 with its header line
  (after-gate2:2, +unity6, pid 155343); left halves are tied to +unity5 by pid 128426 (restarts-rp-unity5.txt:2 and
  4), not by a header line of their own, and the card says which session; grey/colour pictures and the scale-2
  picture are said to have no script output; the upgrade picture and file are named "first gate build".
  **Not answered** (small): "two short-lived image loader processes" (card line 130, gate/target-test.txt:20):
  smoke shows two more processes, not that they are short-lived; "the greeter (it does not use this indicator
  here)" still has no raw line; "no installed theme does" (card line 41) rests on four themes in theme-links.txt.
- R1-6 (changelog wording too broad): **answered.** "A theme icon that is a regular file, or a link to another
  indicator-keyboard-* file, is used as before" is what the rule does; the card names the other-name case.

### C. The new code

3. The move of the handler: the body of reset_icons() (main.vala:66-88) is the old lambda's body
   (308699d main.vala:76-98) statement for statement: the null check and loop over `sources`, the three menu
   blocks in the same order, update_indicator_action(). Nothing lost, nothing added. The icon theme connection is
   otherwise unchanged and still inside `if (icon_theme != null)`.
4. `[DBus (visible = false)]` on reset_icons: the class is a D-Bus interface (main.vala:19) and the file marks
   private helpers the same way (57 uses, e.g. lines 171-271); a private method is not exported in any case.
5. The notify handler: reset_icons() takes no parameters; Vala lets a handler leave out a signal's parameters and
   generates a wrapper. It compiled (valac 0.56.18, no warning on these lines in the log; the only main.vala
   warnings are old deprecations) and the row shows it firing. The generated C was not read.
6. Null and order: Gtk.Settings.get_default() is taken as nullable and checked (lines 105-109); it sits inside
   `if (use_gtk)` after Gtk.init_check. A signal before `sources` exists is harmless: every block of reset_icons
   is guarded (sources, the three menus, indicator_action), exactly as the old handler was for the icon theme.
   GTK loads the new theme in its own class handler before user handlers run; the 353 bytes right after the
   GTK-only step agree. The session's switch now redraws twice (GTK theme, then icon theme); harmless.
   Without --use-gtk nothing changed.

### D. Build, changelog, records

7. out4: manifest task UNITY-20261225-003, source_commit 3b44ae1884383a8d6db198e67b80f07215061c49, tree
   ade14c48... = `git rev-parse 3b44ae1^{tree}`, HEAD of the package = 3b44ae1, result PASS, 17:07:47-17:15:43Z.
   .deb sha256 9590efdf305c3612ee834ce88b804b0edcfafc4557d8957fb4647c135eee5606 = manifest = gate2-install-gt-t1.txt:3
   = gate/target-test.txt:4 = the card's build/ copy; ddeb 6f019b87... and the log 17900651... equal the manifest;
   the manifest copy in the card equals out4's.
8. Binary: out4's service has "notify::gtk-theme-name", a string "background", and imports
   gtk_settings_get_default; out3's has none of the three. Both have UnityPanelWidget, gnome-panel-menu-bar,
   unity-panel, realpath. File lists equal; Version and Depends equal. The .deb's changelog is the new text.
9. Build tests: indicator-keyboard-test, 12 ok, PASS (log lines 3169-3401); still without --use-gtk.
10. Changelog: against 308699d 16 insertions, 0 deletions. Wording true: the rule sentence (finding B, R1-6);
    "After the upgrade the globe stays until the indicator's service restarts or the next login" is shown on the
    first gate build only (upgrade-in-session-first-gate-build.txt:7-8), which the card says; "draw it again when
    the GTK theme changes" is the nine-step row. Date: finding 2.
11. Binary names: unchanged, both live (checked in round 1 against the published Packages).
12. Table, card lines 59-66: equal to control-c1-unity5.txt:8-23 and after-gate2-n3-c4-y4.txt:6-21.
    Before/after pictures: globes left (18:33), En1/Ru/En2 right (19:18, 19:19), three different menu icons.

## What I ran myself

- `git diff 308699d 3b44ae1`, `diff f5541a2 3b44ae1`, `log`, `diff --stat`, `show 308699d:lib/main.vala`,
  `rev-parse 3b44ae1 '3b44ae1^{tree}' HEAD` -> 3b44ae18..., ade14c48335b3719d557b635da2d7cb1895bfe0d, 3b44ae18...
- sha256sum of out4 and of the card's build/ files (values in finding 7).
- `dpkg-deb -x` of out4's .deb into my scratch directory; `strings -a | grep -c`:
    out3: gtk-theme-name 0, ^background$ 0, UnityPanelWidget 1, gnome-panel-menu-bar 1, unity-panel 1, realpath 1;
          gtk_settings_get_default in `nm -D`: 0
    out4: notify::gtk-theme-name 1, ^background$ 1, UnityPanelWidget 1, gnome-panel-menu-bar 1, unity-panel 1,
          realpath 1; gtk_settings_get_default: 1
  file lists of the two .debs: equal; `dpkg-deb -f ... Version Depends`: equal.
- grep of out4's sbuild log for test results and Vala warnings.
- `diff` of smoke-after-unity6.txt (without its first line) and smoke-before.txt: two lines more (glycin-image-rs,
  bwrap) and "# smoke rc 0".
- Opened: panel-theme-steps-gate2.png, panel-gtk-theme-only-first-gate-build.png, panel-before-unity5-after-unity6.png,
  menu-before-unity5-after-unity6.png, panel-after-many-times-row-unity6.png, and ~/work/a/1225-003/pics/after-many-gate2.png.

## Not checked

- Anything on the test machine. The Vala-generated C. GTK internals (no GTK or valac on this machine).
- Unity's panel code at +unity27 (read at +unity12 in round 1).

## Round 1

INCOMPLETE

Adversarial Verifier, round 1, UNITY-20261225-003 (indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity6).
Review status: REVIEWED (no VM operated, no ssh; the test-machine rows are the implementer's).
Written 2026-12-25 about 16:55 UTC. Card = docs/research/UNITY-20261225-003-keyboard-indicator-globe/README.md.
Unity source read: /home/claude/work/a/unity-distro-040/packages/unity (7b0eca27, +unity12, 2026-09-29), an OLDER
checkout than the +unity27 on the test machine; findings 1 and 3 rely on it.

The link rule does what the card says in every case I could construct, the build is the gate build and contains the
change, and the before/after table matches its raw files cell by cell. The verdict is INCOMPLETE because the colour
change adds a state the indicator did not have before (the drawn picture now depends on the GTK theme), and no row
shows that the picture follows a GTK theme change that is not accompanied by an icon theme change (finding 1).
Findings 2-5 are card statements that the raw files do not carry or contradict.

## Findings

### A. Missing proof (reason for INCOMPLETE)

1. **The drawn icon is cached and is invalidated only by an icon theme change, not by a GTK theme change.**
   lib/main.vala:73-79 connects `Gtk.IconTheme.changed` and sets `source.icon = null`; the other resets are
   subscript/show_subscript/use_gtk (lib/source.vala:61,66,71) and a rebuilt source list (main.vala:826). Nothing
   listens to the GTK theme. Before 6809e8d that was harmless: the drawing was a fixed grey. After it the colour is
   read once from the style (source.vala:373) and kept. Plausible result: gtk-theme alone goes Yaru-dark -> Yaru (or
   the two settings arrive icon theme first, GTK theme second) and the panel keeps a white box on a light panel, or a
   dark box on a dark panel, until the next icon theme change, layout list edit or restart.
   No row covers it: tests/pics.sh:16 sets gtk-theme first and icon-theme second and then waits 4 s (the order that
   works); tests/many2.sh:18 changes only gtk-theme 20 times but ends on the default and reads only the byte count
   after the loop (raw/after-c3-y3-gate-build.txt:24, 360 bytes = the dark-theme value), so it shows "no crash", not
   "the colour followed". Whether GTK 3.24 emits IconTheme.changed on a gtk-theme-name change I could not check here
   (no GTK on this machine); I believe it does not.
   Needed: on +unity6, gtk-theme only changed to Yaru with the icon theme left alone, then the exported image read
   (byte count or the picture) and a panel picture; the same through the session's own dark/light switch (whatever
   the user clicks), with the order of the two settings recorded. If the picture stays, the fix is one more reset
   on the GTK theme setting, or the card must name it under Limits.

### B. Card says more than, or other than, the raw files

2. **Memory range is wrong for +unity5.** Card line 68: "the indicator's memory 39.7 to 42.8 MB throughout".
   raw/many-y2-unpatched.txt:5 has 43196 kB (43.2 MB) after the 20 GTK theme changes on +unity5. The +unity6 row is
   39692 to 42748 kB (after-c3-y3:20-26), i.e. 39.7 to 42.7. Over both rows the range is 39.7 to 43.2 MB. The panel
   service (48252/48544 kB) and compiz (177304/177476 kB) numbers are right (after-c3-y3:1,29).

3. **"with the style path and classes Unity's panel uses" (card line 40-41) is not exact.** Unity's context
   (PanelStyle.cpp:83-90, 187-203 in the old checkout) has three classes: `background`, `gnome-panel-menu-bar`,
   `unity-panel`. The patch adds two; `background` is left out (source.vala:348-349). Path and name are the same
   (Widget > MenuBar > MenuItem, name UnityPanelWidget on the last element). Under Yaru and Yaru-dark the pictures
   show the right colour, so there the missing class does not matter. Under a GTK theme with no rule for
   `.unity-panel` / `.gnome-panel-menu-bar` / `#UnityPanelWidget`, the panel itself would take its text colour from
   the theme's `.background` rule and the indicator would not: with no matching rule and no parent context it gets
   GTK's initial value of `color`. From memory of GTK 3 that is opaque white (not transparent), which on a light
   panel would be close to the background; not checked (no GTK source or library here). The card's Limits do say
   other GTK themes were not tested; the sentence about classes should be corrected or the class added.

4. **Empty reads after restarts are in the raw files and not in the card.**
   raw/many-y2-unpatched.txt:6-7 (+unity5): after the 10 restarts and again after the restore the export read is
   empty ("result success; " and nothing), where every other line has "panel: title ... icon: ...". The process was
   alive (pid 104985, 39764 kB) and answered later (raw/control-c1-unity5.txt:7-11, same pid). The same emptiness is
   in the implementer's runs/control-c2-unity6.txt (first test build, three reads under the default theme, not
   copied to the card). kdump.py's errors go to /dev/null (many2.sh:10, ctl.sh:14), so the cause is not recorded.
   The card's sentence "ten restarts in the many-times row, after which the pictures show the indicator" (line 81-82)
   has a raw line only for +unity6 (after-c3-y3:25); for +unity5 the read failed and there is no picture. This
   touches the card's own "indicator missing after a restart, not explained" paragraph and belongs in it.
   Also not in the card: raw/restarts-rp-unity5.txt:17, the panel service logged "Could not activate service
   indicator-keyboard" once per restart (12 of 12), and once at the upgrade (raw/upgrade-in-session.txt:9).
   restarts-rp lines 5-16 are cut at 70 characters before the icon, so that row rests on the picture alone, and the
   picture shows 3 of the 13 screenshots (00, 01, 12).

5. **Sentences with no raw line.**
   - Card line 103-104 "stack comparison 59 packages, 0 differ": raw/back-to-unity5.txt has two lines, neither is a
     stack comparison; no such line in raw/ or in ~/work/a/1225-003/runs/*.txt.
   - Card line 59 "Pictures in a fresh session": panel-before-unity5-after-unity6.png was assembled at 16:45:49 from
     the n1 shots; raw/pics-n1-relogin-r4.txt:1 shows n1 ran with pid 143066, the process left by the ten restarts,
     before the new login (pid 147101, line 4). Only the menu picture's right half (clock 18:46, n2) is from the new
     session. The header line that pics.sh:8 prints (version, pid, unity) is missing from pics-n1-relogin-r4.txt, and
     there is no pics-*.txt in raw/ for the "before" halves (b1, 16:33-16:35) or for g1/h1 (grey vs colour), so the
     version behind each half is known only from clock times in the pictures against upgrade-in-session.txt:1.
   - Card line 101-102 "two short-lived image loader processes": smoke-after-unity6.txt:77-78 lists
     glycin-image-rs and bwrap; that they are short-lived is not shown.
   - Card line 95 "the greeter (it does not use this indicator here)": no raw line.
   - Card line 30 "Ayatana ... 318 icons", line 28-29 Yaru issue 3802: behind them is found/REPORT.md, outside the
     card directory; I did not re-check the sources.
   - menu-grey-vs-theme-colour.png and panel-grey-vs-theme-colour.png are from the two test builds (clocks 18:19/
     18:20 and 18:28), not from the gate build; the card says so in line 100 but not at the pictures.

6. **Changelog: "Themes with real layout icons keep them" has an exception.** A theme whose layout icon is a link
   to a real letter file under another name (indicator-keyboard-Ru.svg -> ru.svg, or -> ../flags/ru.svg) is taken
   for generic and replaced by the drawing (my run below, row "realRu-othername"). The opposite miss: a link to any
   file whose name begins with indicator-keyboard- is kept even if that file is generic
   (indicator-keyboard-symbolic.svg, row "Fr"), and hard links or copies of one globe are not seen at all (row
   "hard"). None of the themes in raw/theme-links.txt does this; DESIGN.md says no other installed theme has such
   names but the card's raw file lists only four themes. Acceptable as a rule; the changelog and card sentence are
   broader than the rule.

### C. Checked and found right

7. Link rule (source.vala:449-463), by reasoning and by a C mirror of it (below): relative link, absolute link,
   chain of links, link seen through a linked directory -> drawn; regular file, link to a layout-named file in the
   same or another directory -> theme; dangling link and link loop -> realpath fails -> theme, as before; no file
   name (resource icon) -> theme. No path loses the icon: create_icon() returns null only without --use-gtk or
   without a screen, and then generic_icon is used (source.vala:512-518). Without --use-gtk the code path is
   unchanged (source.vala:507-509; the new lines are inside `if (_use_gtk)`).
   Vala ownership: get_filename() is unowned in the vapi and is copied into the owned `string?`; Posix.realpath
   returns an owned malloc string that Vala frees with g_free (same allocator since GLib 2.46); get_basename is a
   temporary. I expect no leak and no double free. NOT checked: the generated C (it exists only inside the build
   chroot; the build compiles with `gcc -w`, so the log has no warnings to read). `--pkg posix` was already on the
   valac line (lib/Makefile.am:22; sbuild log line 2999).
8. Table, card lines 50-57: every cell equals raw/control-c1-unity5.txt:8-23 and after-c3-y3-gate-build.txt:3-18.
   Byte counts change 323/367/353 -> 332/360/354, consistent with a colour-only change of the drawing. 571 names,
   571 links to language.svg in Yaru and Yaru-dark, 0 links in ubuntu-mono: raw/theme-links.txt:1-6. Theme chain and
   override: many-y2:10-21. Counts 60/30/20/10: many2.sh:14-20. NRestarts 0, core dumps 0, empty journal filter:
   many-y2:1-9, after-c3-y3:20-28 ("crash files: 3" before and after, unchanged).
9. Pictures opened, all nine. Left halves: one globe for three layouts, panel and menu, dark and light. Right
   halves: En1 / Ru / En2 on the panel, three different icons in the menu rows; light boxes on the dark panel and
   menu, dark boxes on the light ones. panel-upgrade-in-session: globe, globe, En1, En1. panel-after-new-login: En1.
   panel-yaru-vs-adwaita: globe above, grey En1 below. scale2: a readable "Ru" box, slightly soft. They show what
   the card says, with the provenance gaps of finding 5.
10. Build: manifest source_commit f5541a26844f8f639189916d6eb221c66737bef3, source_tree_hash 046e76a0... equals
    `git rev-parse f5541a2^{tree}`; worktree clean; result PASS; build 16:32:36-16:39:33 UTC. .deb sha256 4eb20242...
    = manifest = raw/upgrade-in-session.txt:2 = the copy in the card's build/. Log sha256 11d78db9... = manifest.
    The service binary of +unity6 has the strings UnityPanelWidget, gnome-panel-menu-bar, unity-panel and imports
    realpath, g_file_test, gtk_widget_path_iter_set_name, gtk_style_context_add_class; the published +unity5 binary
    has none of the three strings and no realpath. File lists of the two .debs are equal; Depends equal.
    Build tests: one, indicator-keyboard-test, 12 cases ok (log lines 3169-3402). It links ../lib/input-sources.vala
    only (log line 3129) and starts the service without --use-gtk, so it does not reach the icon choice or the
    drawing, as the card says in line 92-93.
11. Changelog: `git diff --stat 308699d f5541a2 -- debian/changelog` = 14 insertions, 0 deletions. Trailer
    "Fri, 25 Dec 2026 16:31:37 +0000": UTC, equal to the commit time of f5541a2 and later than a8f7b8b (16:01:16),
    9824e77 (16:01:25), 6809e8d (16:18:08). 25 Dec 2026 is a Friday.
12. New binary names: none. Manifest names indicator-keyboard and indicator-keyboard-dbgsym; both are in
    /srv/aptly/public/dists/resolute/main/binary-amd64/Packages (lines 4026 and 4141, +unity5).
13. Font: the description is still taken from the same context (source.vala:374) and its size is overridden (12 and
    8 px); the glyphs in the grey and the colour pictures look the same. No sign that the new path changes the font
    under Yaru; under other GTK themes untested, as for the colour.

## What I ran myself

No command was refused by the hook. Nothing was run on any VM. No aptly, apt, sbuild, git commit/push.
Scratch: /tmp/claude-1000/-home-claude/d31cb586-8594-4ec3-b37b-c4e4bf6e105b/scratchpad/v1225

(a) `git -C packages/indicator-keyboard diff 308699d f5541a2`, `log`, `diff --stat -- debian/changelog`
    (1 file changed, 14 insertions(+)), `rev-parse 'f5541a2^{tree}'` -> 046e76a0072f16932a4a4c299effa080ca5b3a94.

(b) sha256sum of out3 and of the card's build/ copies:
    4eb2024210a29693eeaf1bba1b75e9d1e52075fbc44974501204b8af920570e2  indicator-keyboard_..._+unity6_amd64.deb (both)
    77aed86bd0f359fe653d8aa2f24b02536d9e183b861784804e5ac9a4214686d7  indicator-keyboard-dbgsym_..._+unity6_amd64.ddeb (both)
    11d78db963bcd7edfb42f741e85e60c8ffc6d74d0a5130ed9e852990eb4b634c  ...-sbuild.log

(c) `dpkg-deb -x` of the +unity6 .deb and of the published +unity5 .deb into the scratch directory; file lists
    equal; `strings -a | grep -c` on usr/libexec/indicator-keyboard/indicator-keyboard-service:
      u5: UnityPanelWidget 0, gnome-panel-menu-bar 0, unity-panel 0, indicator-keyboard- 1, realpath 0
      u6: UnityPanelWidget 1, gnome-panel-menu-bar 1, unity-panel 1, indicator-keyboard- 1, realpath 1
    `nm -D` u6: U g_file_test, U gtk_style_context_add_class, U gtk_widget_path_iter_set_name, U realpath@GLIBC_2.3
    (the grep printed nothing for u5).

(d) A C mirror of is_generic_icon() (lstat + S_ISLNK, realpath(path, NULL), basename prefix), prog/rule.c, on a
    directory of test links. It mirrors the rule, not the Vala code or GTK's lookup (no valac and no GTK here):
      a/indicator-keyboard-En-1.svg (regular file)                  theme (not a link)
      a/indicator-keyboard-Ru.svg -> language.svg                   DRAWN (generic)
      a/indicator-keyboard-abs.svg -> /abs/.../language.svg         DRAWN (generic)
      a/indicator-keyboard-chain2.svg -> chain1 -> Ru -> language   DRAWN (generic)
      a/indicator-keyboard-otherdir.svg -> ../b/indicator-keyboard-Xx.svg   theme (link to a layout-named file)
      a/indicator-keyboard-realRu-othername.svg -> ../b/ru.svg      DRAWN (generic)
      a/indicator-keyboard-dangling.svg -> nothing.svg              theme (realpath failed: No such file or directory)
      a/indicator-keyboard-En-2.svg -> indicator-keyboard-En-1.svg  theme (link to a layout-named file)
      a/indicator-keyboard-Fr.svg -> indicator-keyboard-symbolic.svg  theme (link to a layout-named file)
      a/indicator-keyboard-loopA.svg <-> loopB                      theme (realpath failed: Too many levels of symbolic links)
      linkdir/indicator-keyboard-En-1.svg (dir is a link)           theme (not a link)
      linkdir/indicator-keyboard-Ru.svg                             DRAWN (generic)
      a/indicator-keyboard-hard.svg (hard link to language.svg)     theme (not a link)
      a/missing.svg                                                 theme (not a link)

(e) grep of the sbuild log for the valac lines, the test results and the changed file; grep of
    /srv/aptly/public/dists/resolute/main/binary-amd64/Packages for the two package names (read only).

## Not checked

- Anything on the test machine; the original failure and the patched result were not reproduced by me.
- The Vala-generated C of is_generic_icon (ownership reasoned from the vapi only).
- GTK's initial `color` value and whether IconTheme.changed fires on a GTK theme change (no GTK on this machine).
- Unity's panel style code at +unity27 (read at +unity12).
- The upstream facts in found/REPORT.md.
