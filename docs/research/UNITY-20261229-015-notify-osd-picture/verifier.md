# Verifier: UNITY-20261229-015, notify-osd 0.9.35+20.04.20191129-3+unity4

Verdict: PASS, with one LOW finding on the time in a record. Second pass, card as on disk on 2026-12-29, 22:10 UTC (not committed).

Source `218d9bf` on `e51d97b`; source and built .deb are the same as in the first pass. The first pass (22:05 UTC) was INCOMPLETE: no defect in code, packaging or build, but two claims without a record, two rows missing from the "not tested" list and one wrong number.

## Open

- LOW. gate/stack-before.txt gives 21:55Z and says "before the package was installed". gate/rows.txt has the new notify-osd, started after the installation and the new login, at 23:55:00 local time, which is 21:55:00Z; so the comparison was earlier than 21:55, or the time is rounded. The file says itself that its line was copied from the session's output, not written by the tool. Correct the time from the session.

## The points of the first pass

1. Sanitizers: closed. gate/unit-test-sanitizers.txt has the command, the 25 cases and exit code 0. Repeated by the Verifier, see "Own run".
2. 59 packages equal to the published ones: closed by gate/stack-before.txt (59 installed, 0 differ), apart from the time above.
3. A picture that does not pass the check: closed. Named under NOT TESTED (unit test only); README.md says "by reading".
4. A picture that arrives while the screen is locked: closed. Named under NOT TESTED.
5. Size for each picture: closed. README.md says 68 KB for a picture of 64 KB; the records give 67.6 KB.
6. Scripts: closed. tests/s.sh is there; target-test.txt says which rows came from the scripts, from the screenshot and from smoke.sh.
7. A bubble that is updated with a refused picture keeps the one it had: now in README.md. The entry in docs/PATCHES.md is still to be made; the owner makes it when +unity3 is merged.

## 1. Change

- Minimal: changelog, patch 0005, series, debian/rules. `picture.c` is in the lists of the program, test-picture and test-modules.
- Sizes: all values are checked to be positive before use; the sums are made in guint64, where the largest possible values fit; the row must fit into rowstride, and all rows into the length of the data. Data that are missing or empty give NULL.
- A last row without padding is accepted, and so are longer data.
- Accepted formats are RGB with 3 and RGBA with 4 channels, 8 bits: all that `gdk_pixbuf_new_from_data()` takes. No well-formed picture is refused that was shown rightly before. Newly refused are messages whose fields contradict each other, for example 4 channels with has_alpha false.
- Ownership: the array from `dbus_g_type_struct_get()` is a copy and is freed once, on both paths, after the pixels were copied. That it is a copy was judged from the memory rows (growth before, 400 pictures without growth after, same pid), not from the dbus-glib source. The pixels belong to the pixbuf, which frees them with `g_free`.
- Callers: `stack_notify_handler()` hands the pixbuf to the bubble, which ignores NULL. `stack_notify_held()` tests for NULL before scaling; `held_add()` frees the pixbuf when it does not keep it.

## 2. Build

- The manifest names `218d9bf`, tree `0d518167`, equal to git. sha256 of the log and of all 7 artifacts equal the manifest; .dsc and .changes agree.
- .debian.tar.xz equals `debian/` of the commit, file by file; the orig tarball equals the other 163 files.
- Log: patches 0001 to 0005 applied, `PASS: test-held`, `PASS: test-picture`, 2 of 2, status successful.
- Against +unity3: the same package names, Depends, file list and modes. One maintainer script, `preinst`, byte for byte the same.

## 3. Records and wording

- The tables in README.md and target-test.txt equal memory-before-build.txt and rows.txt. smoke-before.txt and smoke-after.txt are identical. The screenshot shows a bubble with a picture.
- The public texts describe the change and what a user sees. None explains what a wrong size would do.

## Own run

`picture.c`, `picture.h` and `test-picture.c`, taken from patch 0005, compiled on builder in a scratch directory: plain (-O2 -Wall -Wextra, no warning) and with -fsanitize=address,undefined. Both runs: 25 cases, ok, exit code 0. Nothing was run on the test machine.
