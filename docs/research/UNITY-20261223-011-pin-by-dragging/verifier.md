# Verification of unity +unity38 (UNITY-20261223-011, with UNITY-20270102-002, -006, -008)

Result: **PASS** (REVIEWED). Independent reviewers, 2 January 2027, read only, nothing built or run, no virtual machine. Implementer: B, of -006: A. The coordinator read every difference as well.

- -011: a design review before the code and three rounds on the code. Round 3, on `749951cb`: PASS, no open condition. The released `666d0579` and `1323f4ec` are the same patches on +unity37.
- -002: PASS. A finding of that review is -008.
- -006: no review of its own; read by the coordinator, and in the review of the whole.
- The whole, `bf8f04f5`: PASS WITH REMARKS. No piece touches another: the gap does not read the "starting" mark of a drive, drives that come or go are handled, both callers take the empty answer of the new nux. The dependency on nux is right, and no other package of this source needs it.

Remarks on the whole:
- nux +unity4 must be out first: it is, since 10:13Z.
- Changelog: where a desktop file has to be, where the gap opens, and how long a drive's icon stayed dead. Taken in.
- Rows for the combination: the upgrade with both ways back, a drive beside a new pin, dragging with a screen reader, and those that the card called due. Run with the packages, see `gate/target-test.txt`.
- Wanted, not demanded, and not run: a mounting that fails during a drag; a drive that goes beside the gap.

After `bf8f04f5` only `debian/changelog` changed, up to the released `10324c35`.
