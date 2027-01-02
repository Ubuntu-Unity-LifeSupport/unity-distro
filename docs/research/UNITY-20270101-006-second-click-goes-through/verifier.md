# Verification of unity +unity36 (UNITY-20270101-006)

Result: **PASS** (REVIEWED). Independent reviewer, 1 and 2 January 2027, eight rounds, read only, nothing built or run, no virtual machine. Implementer: B. The coordinator read every difference as well.

- Round 1, first version: PASS WITH CONDITIONS. The close button counted from release to release, so a second click that was held closed the window; a click on a filter and a quick double click elsewhere got no protection.
- Round 2, PASS WITH CONDITIONS: the repair of that had a hole of its own, a first click that is held. Round 3: closed.
- Round 4: the time of the small window counts from the closing of the Dash (the coordinator's finding, shown by a row).
- Round 5, PASS WITH CONDITIONS, after the rows had shown that the HUD and an active Dash were not protected: the press is watched on nux' connection too. The reviewer corrected its rounds 1 and 2, which had assumed one connection, and found that the small window was not made anew after a reload of the shell (shown by a row). Round 6: closed, no open condition on the code.
- Round 7: a press that either connection reports as on the overlay counts (the coordinator's thought). PASS, nothing to change.

The commits after that (`0e30839d`, `2bf303d0`, `99a27a17`) have the same program code; changelog and messages were corrected.

- Round 8: the gate build and the papers. The source package equals commit `99a27a17` (1501 files); 52 test programs, 667 tests, none failed; the library is the one the rows ran on. Six figures or statements of the card corrected.

No unit test covers the laying of the small window or the second connection; only the rows do.

Known and left: see "Limits" in the card. In theory a third quick click while nux lags behind can still close a window.

Not checked by the reviewer: anything live; the rows were run by the implementer.
