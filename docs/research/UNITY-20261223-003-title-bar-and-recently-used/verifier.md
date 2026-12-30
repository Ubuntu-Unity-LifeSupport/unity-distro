# Verification of unity +unity32 (UNITY-20261223-003, with UNITY-20261229-006 and UNITY-20261229-004)

Result: **PASS** (REVIEWED). An independent reviewer, 2026-12-28 to 2026-12-30, several looks, read only; no virtual machine, nothing built. Implementer: B.

## Source and build
- `c27f26de` against the published +unity31: all code commits read, no fault found that stands against the release.
- Manifest, commit, tree, log and the hashes of all packages agree. The build before it (its source differs only in debian/changelog) has the same eight programs and libraries, byte for byte; besides the changelogs only the date inside 28 pictures differs. The rows of that build therefore count for this one.
- The package build runs no unit tests. In a chroot of ours, on this source: settings 7 of 7, password check 6 of 6. The lock screen's controller has no unit test.

## Rows
Counted again from the raw files, not from the summaries: low graphics (19 of 19 switches, and off, on, off after compiz had started again), CCSM three times, the lock screen's rows.

## Conditions, all on the record
- Words of the changelog, a wrong sentence on `gsettings reset`, an incomplete sentence on the smoke list, and a missing row for low graphics after a restart of compiz: done, looked at again or done as asked.
- The title bar pictures of the first night row showed a title at the left; the row with a centred title was run afterwards and was not looked at by the reviewer.

## Not checked
The raw events of Mines and XTerm of 2026-12-30; the first-start rows and the row with the centred title, which came later; the full journals. The rows were run by the implementer and not repeated.
