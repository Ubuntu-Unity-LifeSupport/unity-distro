# Verification of unity +unity34 (UNITY-20261229-003)

Result: **PASS** (REVIEWED; both verdicts were PASS WITH CONDITIONS, the last conditions taken in by the implementer afterwards and not looked at again by the reviewer). Independent reviewer, 2027-01-01, read only, nothing built or run, no virtual machine. Implementer: B.

- First look, `bd728571`: two holes in the rule found by reading, both also in +unity33: the text was found in ".desktop" and "org.gnome." of every file name; a late batch of a longer text could replace rows that still counted as sure. The comparison with the name had no test. Corrections of the card.
- Rows: all counts and times of the card's table recomputed from the raw records with the reviewer's own script; they agree to 0.01 s. The 27 row files equal the raw ones. The tested package had the same program code as `bd728571`.
- Second look, `2f55b4bd`: both holes are closed in the code. One new test did not test its repair; the script with the damages could not see failures of the new tests. Both corrected afterwards (one line in a test, no program code); the coordinator read that difference.
- The commit that runs 52 test programs in the package build does not change the packaged programs: compared with a trial build and the published +unity33.

Known and left: on a very busy builder a test with a short time limit can stop the build without a fault in the code. Text typed at once after the Dash opens can wait for the end of the search. `blender-4.2.1.desktop` counts as "1", so there only the name helps.

Not checked by the reviewer: the running machine; the gate build itself; a preview open during a kept Return, input methods, low graphics; the rows with the final package, which came after the review.
