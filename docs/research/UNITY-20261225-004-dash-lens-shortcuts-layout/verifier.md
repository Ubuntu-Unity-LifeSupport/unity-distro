# Verifier: UNITY-20261225-004

Round 1: INCOMPLETE (records; no finding against the fix). Round 2: PASS. Review status REVIEWED: the verifier operated no VM; all rows from the test machine are the implementer's.

## Round 2

PASS

Adversarial Verifier, round 2, UNITY-20261225-004 (unity +unity28). Status: REVIEWED (no VM, no ssh; the rows from
the test machine are the implementer's). Worktree commit 9dd63ff; packages/unity HEAD 5941f52 (unchanged; the diff
1d5df55..9dd63ff touches only docs/TESTING.md and files of the card: 12 files, no package, no PATCHES change).
Paths are relative to docs/research/UNITY-20261225-004-dash-lens-shortcuts-layout/. A PASS is a verification
result, not permission to publish.

## Round 1 findings against the files

1. Closed. raw/lens2-g2-after-unity28.txt: 35 lines, line 1 "g2 unity ...+unity28", 33 rows, restore line. Its 33
   rows equal the before run's rows in sources, active layout, X list and key (diff empty after removing the row
   tag). The session is raw/install-unity28-second.txt line 7 (19:12:56Z, session 376, +unity28, libunityshell.so
   mapped, 0 deleted .so mappings). README lines 43-48 say the first file is truncated.
2. Closed. raw/pictures-sha256.txt: 114 lines (f1 34, g1 34, g2 34, x1 12); `sha256sum -c` against
   /home/claude/work/a/1225-004/pics: 114 OK, 0 other. README line 47-48 says the pictures are not in the repository.
3. Closed. README lines 66-69: fr alone five keys (rows 19-23), fr+us and fr+ru Q and A (rows 24-27).
   Table count: 5+5+6+2+3+2+2+2+1+1+2+2 = 33; each table row agrees with raw/lens2-f1-before-unity27-read.txt and
   raw/lens2-g2-after-unity28-read.txt; before and after differ in rows 06-16, 29, 32, 33 and in no other.
4. Closed. tests/idle.sh and raw/idle-lock-i1-unity28.txt (6 lines): key and delay 20 s at 19:17:25, locked 21 s
   after the key with LockedHint yes on tty7, tty8 2 s later, after the password LockedHint no on tty7, the same 45 s
   later, idle-delay back to 0. README lines 92-97 explain the first hand-made row.
5. Closed with remarks below. raw/back-to-unity27.txt: five Inst lines to +unity27 from resolute, five dpkg
   downgrade lines, new session 384 on +unity27, "installed 59 differ 0". tests/extra-read.sh reproduces
   raw/extra-x1-read.txt exactly from the local pictures; README lines 87-89 say the ru half rests on the picture.
Minor: README line 109-110 names the unit test's blind spot; docs/TESTING.md has unity-control-center on its own
line with what the log shows.

## Remarks (not blocking)

a. gate/target-test.txt lines 14 and 17 still cite lens2-g1-after-unity28-read.txt and lock-rows-unity28.txt for
   the 33 rows and the idle lock; lines 22-24 add the second run. The card cites g2 and idle-lock-i1. The two
   records should name the same files.
b. raw/back-to-unity27.txt was replaced, not extended: the first way back (19:02:58Z, session 370, differ 0) is no
   longer in the card. The file holds filtered apt output (Inst and dpkg lines), not the command; that nothing was
   removed rests on "installed 59 differ 0".
c. raw/install-unity28-second.txt has hashes and the session line, no apt lines.
d. Unchanged from round 1: raw/smoke-before.txt has no version/time header and no rc line; the install files give
   16 hex digits of each hash (gate/target-test.txt refers to the release record for the full values). Smoke, the
   extra rows and the Super+L / Ctrl+Alt+L rows were run in the first +unity28 session only; the card does not claim
   otherwise.
e. Round 1 remark 10 (Xlib's column order for a letter on a third level) stays as the card's Limits line 120-121.

## Anything the corrections broke

Nothing found. README's new "How the lens is told" paragraph (0.017 or less / 0.067 or more; nearest lens the same
against the before run's us pictures) agrees with my measurements. Times are consistent: install 19:11:55, session
19:12:56, g2 pictures 19:16, idle 19:17:25 to about 19:18:44, way back 19:18:45.

## What I ran myself

- `git diff --stat 1d5df55 9dd63ff`; `git -C packages/unity rev-parse HEAD` = 5941f528...; no PAUSE file.
- In /home/claude/work/a/1225-004/pics: `read.sh g2` equals raw/lens2-g2-after-unity28-read.txt (diff empty);
  `read.sh g2 f1` equals raw/lens2-g2-after-unity28-read-against-before-us.txt (diff empty; 26 rows "another view",
  nearest lens as in the own read, 0.0255-0.0310); tests/read.sh is byte-equal to the read.sh used.
- g1 read against g2 read with the tag removed: diff empty (33 rows).
- Best / second-best distance of the 28 non-us g2 rows to the five g2 us pictures: 23 opened rows at 0 or 0.0173
  against 0.065-0.082; 5 not-opened rows at 0.130.
- `tests/extra-read.sh` in pics: equals raw/extra-x1-read.txt.
- `sha256sum -c raw/pictures-sha256.txt`: 114 OK.
- Looked at g2-01, 07, 08, 09, 10, 20, 28, 29, 32: lens bar and hint agree with the read file (files, music,
  photos, video, applications; 20 and 28 show the desktop).
- No hook refusal occurred. No aptly, apt, sbuild, push or commit; nothing on a VM.

## Round 1

INCOMPLETE

Adversarial Verifier, round 1, UNITY-20261225-004 (unity +unity28). Status of this review: REVIEWED (no VM, no ssh;
all rows from the test machine are the implementer's). Paths below are relative to
docs/research/UNITY-20261225-004-dash-lens-shortcuts-layout/ unless absolute.

Summary: I found no counterexample to the fix. The code change is sound, the built plugin contains it, the 33 picture
readings reproduce from the local pictures and discriminate the lenses with a wide margin. The verdict is INCOMPLETE
because the card states things its raw files do not hold (findings 1-5); none of them needs a code change, 1 needs
either the lost output or a corrected sentence.

## Findings that block PASS

1. raw/lens2-g1-after-unity28.txt holds 4 lines: the relogin line, rows 32 and 33, and "restored". The lens2.py
   header ("g1 unity ...; sources before ...") and rows 01-31 are absent (the before file has 36 lines). README.md
   lines 43-44 say "The scripts' own output, with the X layout list of each row" for this file: true for 2 of 33
   after rows. The same 4-line file is in /home/claude/work/a/1225-004/runs/ (486 bytes), so the output was lost at
   capture, not at copy. What remains for the after run's version: line 1 (relogin.sh: session 351, +unity28, compiz
   maps libunityshell.so, 0 deleted .so mappings, 18:49:09Z). What is lost: the X layout list of after rows 01-31.
   gate/target-test.txt (staged, not committed) repeats the 33-row claim.

2. The g1/f1 pictures that the two -read.txt files are computed from are not in the card (pictures/ has three
   composites only) and no hash of them is recorded; they exist only in /home/claude/work/a/1225-004/pics/. The read
   files cannot be reproduced from the repository.

3. README.md table lines 56-57 group "fr; fr+us (fr); fr+ru (fr)" with keys "Q, semicolon, F" and "A, M". Semicolon,
   M and F were pressed only with fr alone (rows 21, 22, 23); for fr+us and fr+ru only Q and A were pressed (rows
   24-27; tests/lens2.py lines 21-22). The table says more than was run for those two source lists.

4. Lock by idleness, README.md lines 77-80 against raw/lock-rows-unity28.txt lines 10-16:
   - "idle-delay set to 20 s ... locked by idleness after 15 s": a lock 5 s before the delay is not explained.
   - line 11 "LockedHint yes, VT tty7": locked while the session's VT is still shown; lines 12-13 then show LockedHint
     yes on tty8 for 40 s after a typed password. The card explains the first password; it does not say what the
     tty7 sample means.
   - No script in tests/ produces lines 10-16 (win.py produces lines 2-9 only; nothing in tests/ mentions idle).

5. Sentences without a raw line or a script:
   - README.md line 83 "the way back to +unity27 from the repository": raw/back-to-unity27.txt has the relogin line
     and "differ 0" only; the downgrade command, its simulation and its Remove list are not recorded.
   - raw/extra-x1-read.txt: no script in tests/ produces it. Its ru values would fail read.sh's own thresholds
     (files-lens distance 0.0511 > 0.02; Super+D dash area 0.1677 > 0.05). The picture explains both (the settings
     window was open behind, see 9), so the ru half of README.md lines 74-76 rests on the picture alone.
   - raw/smoke-before.txt has no header naming the unity version or time and no "smoke rc" line (the after file has
     both; the other 79 lines are identical, so "equal" holds for the rows).
   - raw/install-unity28.txt gives 16 hex digits of each hash, not the sha256.

## Findings that do not block

6. TESTING.md section "Which packages run tests when they are built" (lines 162-183) against
   raw/build-tests-scan.txt: 22 packages, 22 scan lines, every package is in the group its line supports. Three
   remarks: (a) unity-control-center is under "what it runs was not established", but its log shows it:
   `dh_auto_test || true` runs `make check`, which fails in po/ (POTFILES check, "dh_auto_test: error: make -j4 check
   ... returned exit code 2", UNITY-20261212-013 log line 21831); (b) the reasons given for indicator-sound and
   xorg-server are not in the scan (xorg: log line 5550 "# Check basic functionality of Xvfb" agrees; indicator-sound
   not checked by me); (c) indicator-keyboard "12 cases" against the scan's "13 PASS/ok lines" is right: 12 `ok`
   plus one `PASS:` line.

7. tests/read.sh: the lens threshold cannot confuse two lenses: the five us pictures of g1 differ from each other
   by 0.067-0.099 in the hint region, matched rows are at 0 or 0.0173. The threshold 0.02 is only 0.003 above
   0.0173, and across sessions it fails: g1 read against the f1 us pictures gives "another view" for all 26 opened
   rows (0.0255-0.0310), with the nearest lens equal to the own-reference reading in every row. So comparing the
   after run with its own us pictures is needed, and it is a weakness only in that "us row 01 is applications" is
   assumed; I looked at g1-01..05, 06, 09, 10, 33 and f1-01, 06 myself: lens bar and hint agree with the read files.

8. Unit test: the three mutants are meaningful (m1 and m2 are boundary conditions, m3 is gross). A fourth the test
   misses: returning the last matching letter instead of the first (no two letters of the test share a key code).
   "Stop at a letter without a key" is caught ('x' stands before 'm'). The boundary 0x80 itself is not tested (0xd1
   only). unit/run.out names commit 12e9b7c; unit/unit-test-run.txt line 16-17 shows the new case run, 17 of 17.

9. tests/extra.py states "no application window open"; in the ru half the settings window was open (README says so).
   pictures/overlay-us-ru-unity28.png: lens letters Latin in both; ru shows Super+Ц, Ctrl+Super+В, Alt+Ё as the card
   says.

10. Xlib's lookup order (README line 101, "not read in source"): XKeysymToKeycode walks symbol columns, not groups;
    a key with more than two levels shifts where its second group starts. For a layout that has a lens letter only
    on a third level the result is not established. Not read in source by me either; the tested layouts are covered
    by raw/keycodes-by-layout-list.txt.

## The change (read by me, packages/unity 30e6645..5941f52)

- The new step is inside `if (super_keypressed_)`, after the launcher and after the name comparison, each guarded by
  `!skip_other_plugins`: it cannot fire without Super, nor after the launcher or the name comparison took the key.
- Keypad: only key_sym is rewritten; the step uses event->xkey.keycode, and no letter's code is a keypad code.
- Switcher/spread: the step runs where the name comparison already ran; CheckShortcutActivation ends the spread as
  before. No new path.
- A key that carries a lens letter only in a later group while the active layout has the letter elsewhere (azerty,
  US position A): keycode_of('a') gives the active layout's key (24), so no match; rows 20, 25, 27 show it.
- A match sets skip_other_plugins through the same CheckShortcutActivation: swallowed as the name comparison does.
- `XKeysymToKeycode(dpy, c)` with `char`: the helper passes only values below 0x80, so no sign extension; ASCII
  0x20-0x7e are their own keysyms; values below 0x20 give code 0, which never matches. KeyCode to unsigned is fine.
- `std::string(1, shortcut).c_str()`: the temporary lives to the end of the full expression; the callee copies.
- Changelog: 15 additions, 0 deletions; date "Fri, 25 Dec 2026 18:25:34 +0000", code commit author date 18:05:44 +0000.
- One behaviour beside the card: a scope with an upper-case shortcut letter would now match (never did before); no
  installed scope has one (raw/scope-shortcuts.txt).

## The build

- /srv/build/A-1225-004/out1 manifest: source_commit 5941f52..., source_tree_hash 00a22616... equals
  `git rev-parse 5941f52^{tree}`; result PASS; every file equals its copy under the card's build/.
- .deb hashes: the five 16-digit prefixes of raw/install-unity28.txt equal the built files'.
- Ten binary names, all present in /srv/aptly/public/dists/resolute/main/binary-amd64/Packages (each at +unity27).
- Plugin: libunityshell.so of the built unity .deb against the published +unity27:
  `nm -D --demangle`: new has `T unity::impl::ShortcutForKeycode(std::vector<char> const&, unsigned int,
  std::function<unsigned int (char)> const&)` at 0x258aa0, old has none; calls to XKeysymToKeycode@plt 9 against 8,
  to CheckShortcutActivation 2 against 1, to dash::Controller::GetAllShortcuts 2 against 1. The source tarball's
  unityshell.cpp, UnityshellPrivate.cpp/.h and debian/changelog are byte-equal to 5941f52.
- The build log runs no tests (line 10229 "-- Tests disabled, compile with -DENABLE_UNIT_TESTS=ON"), as the card says.

## What I ran myself

- `git -C packages/unity diff 30e6645 5941f52` and `--stat`: 5 files, 81 insertions, 0 deletions.
- tests/read.sh in /home/claude/work/a/1225-004/pics: `read.sh g1` and `read.sh f1` outputs are identical to the two
  raw -read.txt files (diff empty); `read.sh g1 f1`: 26 rows "another view (nearest <same lens>, 0.0255..0.0310)",
  7 rows unchanged.
- ImageMagick compare of the five g1 us pictures in 330x75+110+48: off-diagonal 0.0667-0.0992; best/second best
  per opened g1 row: 0 or 0.0173498 against 0.065-0.082.
- Row count: 33 and 33; table rows sum to 33; before/after differ in rows 06-16, 29, 32, 33 (14 rows) and in no other.
- `diff raw/smoke-before.txt raw/smoke-after-unity28.txt`: only the header line and "# smoke rc 0" of the after file.
- cmp of raw/* with /home/claude/work/a/1225-004/runs/*: all equal.
- dpkg-deb -x of the built and the published unity .deb into a mktemp directory (removed), nm/objdump as above;
  sha256sum of out1's packages; awk over the Packages index; grep of the unity-control-center, indicator-keyboard,
  nux, xorg-server and unity build logs.
- No hook refusal occurred. Nothing was run on a VM; no aptly, apt, sbuild, push or commit.

## To reach PASS

Either the full output of the after run (or a rerun of lens2.py on +unity28) or a corrected sentence at README
lines 43-44 saying what was lost; the pictures or their hashes in the card; the table split for fr+us / fr+ru; the
idle-lock row explained with its script; the way-back command's output; the script behind extra-x1-read.txt.
