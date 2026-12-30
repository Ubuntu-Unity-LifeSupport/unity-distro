# UNITY-20261223-013: verifier, notify-osd 0.9.35+20.04.20191129-3+unity5
Verdict: PASS

Second pass, source `c104b04`. From the code, the records and the built files; I ran nothing on a desktop and did not compile actions.c (no GTK
headers here). What is said about GTK's behaviour is by reading, unless a row is named. The first pass (`41a0cf2`) was INCOMPLETE.

## Open findings (none blocks the gate)

G1 (low, README). "A program can update its notification many times a second" holds while the buttons stay the same. If a LABEL or key changes ("Restart (59)"),
  `fill_window()` builds all buttons anew and sets `moved_at`: no click for 0.3 s after each such update, and the chosen button is lost. Faster than every
  0.3 s, neither the buttons nor the cross can be clicked. The guard itself is right (new buttons under the pointer); it was so in `41a0cf2` too,
  and the first pass did not name it. One line under Limits.
G2 (low, README). The scroller stays when a long text gets short again (picture text-got-short-again). With a default action the title then
  remains the only place for that click; a click on the short text does nothing. README ties this to a long text only.
G3 (low, looks). Right to left, a title of three lines stands on the left while the text below it is on the right (picture right-to-left; the texts are Russian).
G4 = F9 (owed at the gate). docs/PATCHES.md has no rows for +unity4 and +unity5 yet; planned, +unity4 goes first.

## 1. The change 41a0cf2..c104b04

Only actions.c (in patch 0006), the patch header and the changelog differ; stack.c, dnd.c, po and tests are the same.
- `keep_height()`: measures all that is above the buttons at the width inside padding and border; it keeps the greatest height as a size request. Because the request is
  part of the next measurement, a shorter text gives the same height and returns early: no move, no guard, windows below stay. This repairs F1.
- `moved_at` is set when it grows, when the scroller comes, when the actions change, and by the layout when a window moves. A press before that is refused at the release.
- The scroller comes once and stays; the rebuild uses the kept height, so the buttons do not jump back.
- A change of the actions sets `top_height` to 0: the window may shrink, with the guard on. Right.
- A text that grows line by line: each growth costs 0.3 s, but the height is limited (name one line, title three, text ten, then the scroller). That is about
  a dozen steps, so some 4 s at the worst, and only if they come faster than 0.3 s; after that never again for the same actions.
- Font or scale changed while a window is open: the kept height does not get smaller, so a smaller font leaves empty space; with a larger one the window's own width stays
  old and the measurement uses the new one, so an update may move the buttons without the guard. README names the font as a limit ("only partly"). Rare, accepted.
- Right to left: only heights and the sum of both paddings are used, nothing depends on the side.

## 2. Build

Manifest: `c104b04`, tree 44be46df, PASS; sha256 of the log and all seven artifacts equal it. debian.tar.xz equals debian/ of the worktree; the .dsc has its hash.
Log: PASS test-held, PASS test-picture, 2 of 2; no compiler warning in actions.c or stack.c. Two old lintian warnings.
Package names, preinst and conffiles as +unity4. Depends: only libgtk-3-0t64 rises, >= 3.9.10 to >= 3.19.12.
New files: usr/share/applications/notify-osd.desktop, usr/share/locale/uk/LC_MESSAGES/notify-osd.mo. Russian and Ukrainian: `msgfmt -c` clean, 3 of 3.

## 3. Claims against the records

Sha256 on target (410b3591...) equals the .deb, and the running program was compared with the one in the package. Every PASS row in target-test.txt has a record or a
picture that shows it. I looked at all 13 pictures; they show what is said. Among them: changing text 3 + 3 and the window below 3 of 3;
"foreign" (the second program gets number 2, its close does nothing, the owner's close gives reason 3); limit 50 with an update of the first; twelve messages with
"8 more"; number 6 at the top once urgent; Unity's own lock, three clicks and no signal. Smoke: one more line, update-notifier.
image-data and image_data were seen on a test build only, as the card says; that code did not change. NOT TESTED is complete as far as I can see.

## 4. The first pass

F1 repaired in code, with rows. F2 repaired (changelog and header name the urgent one over a full screen). F3 rows made; clicks within the 0.3 s are listed as not tested.
F4 void rows replaced by a full series; the void first series is mentioned. F5, F6, F7 in README. F8 mouse.py added, records of lock and Orca added, foreign names explained.
F9 open (G4).
