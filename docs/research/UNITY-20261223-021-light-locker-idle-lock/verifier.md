# UNITY-20261223-021: verification

Result: PASS (REVIEWED, PATCH_CORRECT) (independent verifier, 2026-12-24, two rounds). Nothing was run again by the
verifier: the code, the build records and the logs of the tester's runs were read and recomputed.

Round 1 was INCOMPLETE, on statements of the written record: the invariant and the known limits said more than the runs
carry, one run counted as valid had been void (the count with the short wait is 2 of 30, not 2 of 31), and the samples
of five rows had not been kept as files. The record was corrected, and a further series with a lock delay of 5 s was run
for a question of that round. Round 2 passed; it asked for six corrections of wording and numbers, which were made.

Scope:
- the build of commit 479a6f6: the files against their hash list, the program against the one the series ran on (the
  same; the packages differ in the changelog only);
- patches 0020 and 0021 against the approved design, and that they act only on their own paths;
- the rows of the target tests from the raw bus logs, LightDM's log and the journal;
- the 12 runs with a lock delay of 5 s, recomputed: no lock request within 2 s after an unlock in any of them. The
  verifier's note: 3 runs for each form leave a wide margin, and that Unity drops its timer in that form is concluded
  from the missing request, not seen.

The changes that the changelog lists under +unity8 (0014, 0017, 0018, 0019) had their own verification, also in two
rounds: round 1 asked for corrected times (a fault of the test scripts' clock format) and a corrected record; round 2,
2026-12-24, on commit 39514aa: PASS (REVIEWED, PATCH_CORRECT).

Not read by the verifier: the suspend count of 2026-12-25 on the newer X server, the later runs with unity +unity30, and
the short round before the release.
