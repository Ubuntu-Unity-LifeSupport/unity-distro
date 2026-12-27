# UNITY-20261223-021: verification

This is the package maintainers' summary of two private reports of an independent reviewer. It is not the reviewer's own
text, except for the table at the end, which is copied unchanged from the second report.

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

Read later by other independent verifiers, 2026-12-27, from the raw logs:
- the series with unity +unity30: 301 unlocks, all open after one password, no second lock, no session change answered later
  than 1.1 s, 1204 console switches complete (counted again with the verifier's own script);
- the short round on the present stack: every row meets the criterion written before the runs. Resting on the tester's word:
  the hashes of the installed files on the test machine, that apt refuses this version without lightdm +unity4, that no new
  crash file appeared, and the setting of the lock delay (it follows from the measured 5.6 s).

Of the 20 suspends of 2026-12-25 with the dialog open 15 were read by a verifier of another task; 5 were not.

## From the second report, unchanged: the 12 runs with a lock delay of 5 s, recomputed by the reviewer

A: idle while a text console is in front, +unity9. D: the same with the log-out dialog open, +unity9. E: the same as D on
the +unity8 build. S: idle on the visible session, then a suspend, on the published +unity7.

| run | logind Unlock | Unity lock request within 2 s | at the return: order | hidden after chvt 7 | other |
|---|---|---|---|---|---|
| A1 | 13:59:14.805 | none (none in the run) | "available" first by 0.077 s | 11.32 s | IDLE -> light-locker's lock 5.110 s |
| A2 | 14:02:00.483 | none (none in the run) | "available" first by 0.129 s | 11.62 s | 5.286 s |
| A3 | 14:03:14.118 | none (none in the run) | SetActive first by 0.132 s | 12.15 s | 5.376 s |
| D1 | 14:04:17.787 | none (none in the run) | SetActive first by 0.186 s | 2.70 s | ask to logind +0.39 s, DM lock +1.95 s |
| D2 | 14:05:27.097 | none (none in the run) | SetActive first by 0.125 s | 2.42 s | |
| D3 | 14:06:36.697 | none (none in the run) | SetActive first by 0.179 s | 2.81 s | |
| E1 | 14:19:24.515 | none | SetActive first by 0.004 s | 16.83 s | new IDLE +10.24 s; IDLE -> Unity's request 5.290 s |
| E2 | 14:20:44.958 | none | "available" first by 0.143 s | 17.00 s | 5.466 s |
| E3 | 14:22:06.066 | none | SetActive first by 0.142 s | 16.41 s | **4.887 s** (stated 5.3-5.5) |
| S1 | 14:31:40.162 | none | (resume) request 0.078 s after "available" | - | IDLE -> PrepareForSleep 2.29 s |
| S2 | 14:33:19.441 | none | request 0.030 s after "available" | - | 2.21 s |
| S3 | 14:34:56.576 | none | request 0.128 s after "available" | - | 2.19 s |
