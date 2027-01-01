# Independent verification, 2027-01-01

Read-only review of 72233e8 and 84d1323 on 1ea1bae by a separate agent, with the build, the design and the rows. It ran nothing on target.

Verdict: PASS WITH CONDITIONS, on the card and the evidence for "no crash"; all met in README.md.
- Patches: apply without fuzz and give the tested tree; only the two repairs and their tests. Delays are handled as before.
- New test run by hand: aborts 3 of 3 on the published code, passes 3 of 3 on the new; also with address and undefined-behaviour sanitizers; the autostart tests 9 of 9.
- Build: successful, 3 of 3 tests; sums of manifest, build-gate and packages agree; the source equals 84d1323; changelog only adds lines; no new package names; no maintainer script changed.
Conditions: the search for crashes could not see one (replaced by the journal's own lines, which show the four of +unity14); the rows of +unity15 were missing in the card; the one process more explained; statements without a file marked; cold start and
reboot were missing when it looked (run afterwards); the sum of the installed program (now in u15-ends.txt, equal to the package's).
