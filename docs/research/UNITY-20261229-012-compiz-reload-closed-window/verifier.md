# Verification of UNITY-20261229-012 (compiz +unity6)

Result: **PASS** (REVIEWED). An independent reviewer, 2026-12-29, two looks, read only; no virtual machine, nothing built. Implementer: B.

## First look: PASS WITH CONDITIONS
No fault found in the code. Read: the patch, every way into and out of the list of closed windows, the holds on them, the counter that goes to -1, the deletion at the start instead of the end of `processEvents()`; plugins of this source and the pointers to windows as far as named below.
Build record: commit, tree, log hash, 1439 of 1439 tests, 24 package names, and the sha256 of the six installed packages in both raw lists, the manifest and the files: all agree. The changelog's diff is additions only.
Ten conditions, all on the record: two rows without a crash that were not named, planned rows not run, reloads not shown by the journal, a wrong count of void rows and of the crashes in row 3, and words that went further than the raw files.

## Second look: PASS WITH CONDITIONS
All ten met. Three small ones left: a file listing to shorten, the 2 s animation of the forty switches to be put on record, one raw file committed empty; and one word in the table. All four were then done by the implementer as asked for; they were not looked at a third time.

## Not checked
The live journal behind the extracts, the dumps themselves, plugins outside this source, every chain of the animation plugin's own window pointers, the present state of upstream and Debian. The rows were run by the implementer and not repeated.
