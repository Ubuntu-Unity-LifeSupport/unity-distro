# Verifier: UNITY-20261229-010, notify-osd 0.9.35+20.04.20191129-3+unity3

Verdict: **PASS**, with two LOW findings on the text of the records. State of `78b9daf7`, 2026-12-29.

First pass (card at `66e813a4`): INCOMPLETE. No defect in code, packaging or build, but two crash cells and several
numbers had no record, and a failed unit had gone from `gate/smoke-after.txt` without a word.

Read only: no build, no virtual machine.

## Code, packaging, build (first pass; package commit and deb unchanged)
- Package tree clean at `e51d97b`. All four patches apply to a scratch copy without fuzz.
- 0003: the only `gtk_main_quit` left in src/ is NameLost in `main.c`; nothing in tests/ needs the removed code. Ids
  skip 0 and every id in use, so a wrap of the counter is safe.
- 0004: all six connections pass the bubble as object, callbacks unchanged, flags 0. A bubble freed in its own
  "completed" handler is freed after the handler returns. No other stale pointer to a bubble found.
- The deb has no postinst. The drop-in is at the unit's path with the four lines of the source. The old postinst is
  not run with `configure` in an update from +unity2.
- Manifest: commit and tree match `e51d97b`; log and artifacts match by sha256. Build successful, test-held 1 of 1,
  lintian 2 warnings, no new compiler warnings in stack.c and bubble.c.
- Debian bug 640120 / 0.9.32-1 (January 2012): confirmed in debian/changelog.

## The first pass's findings now
| Finding | Check | Result |
|---|---|---|
| 1. crash cells without a record | end of `gate/rows.txt`, same text as the script's own output file; deb `6926078c` = `build/` | closed |
| 2. five crashes, only two returns | seven in a row: each old pid is the new pid of the line before, NRestarts 2 to 8 | closed |
| 3. origin of the 0004 crash | `gate/memory/README.txt`, card and PATCHES name the test build; its hash matches the file | closed |
| 4. line gone from `smoke-after.txt` | explained at the end of `rows.txt`; the time given can't be right, see below | explained |
| 5. numbers and wording | 7.3 MB, 14 s, new login (pid 12073, then 13191), pictures, SIGTERM: all there | closed |
| 6. package branch | `origin/a/UNITY-20261229-010` contains `e51d97b` (local tracking branch) | closed |

The patch header of 0004 still does not say that the crash was seen on a test build. Accepted: card and PATCHES do.

## Changed cells of the card
- +unity3, crash before the first bubble: 14461, then 14671, NRestarts=1. Agrees.
- +unity3, after a bubble, 3 of 3: 14803 > 14817 > 15204 > 15229, `notify-send` ok each time. The first and third
  return came without a new restart by systemd, the second with one: as the card says of the gtk-nocsd helper.
- Seven in a row, 5 to 6 s apart: agrees. The systemd limit (five within 10 s) has its own row.
- "14 s after the last full-screen window": agrees with the times in `published-500.txt` and the pauses in the tests.
- +unity2, crash before the first bubble: the lines are marked as copied from the session. I can't check them. They
  fit the unit's `Restart=no`.
- The journal, core frames and first memory series in `gate/memory/README.txt` are copied too; not checkable by me.

## Pictures and public text
- All five opened. Volume key on +unity2: no bubble after the 500, a bubble after the start by hand. +unity3 after the
  update: volume bubble and "after". Locked: login screen, no message. Unlocked: "While locked, secret text".
- `unity3-unlocked.png` also shows the crash dialog for Notify OSD. The scripts' own signals explain it.
- Nothing private: test account "Mike", host name of the test machine, default desktop. The PNG files hold no text
  or EXIF data. New text files: no personal data, no quotes, no security recipe.

## Open findings
1. LOW. `rows.txt` gives 20:12Z for the second smoke run. The file is from 20:10:41Z and was committed at 20:11:00Z
   (`66e813a4`), so the time is wrong. Correct it.
2. LOW. Card, "Does the memory grow?": "notify-osd crashed then (SIGSEGV), see below" - the crash is now described
   above, under Change.

## Not checked
Behaviour on a machine, the core itself, gtk-nocsd's source, Ubuntu's own package, the branches on the server. The
card names what was not tested: a session of days, Orca, Unity's own lock, the 0004 crash made again.
