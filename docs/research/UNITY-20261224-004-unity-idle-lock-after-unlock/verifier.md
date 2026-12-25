# UNITY-20261224-004: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-25, four rounds).
Rounds 1 and 2 were FAIL on the written test record only, not on the code:
statements that said more than the raw files carry (a bound on the paint
wait that the code does not give; a count of runs in which the fix was "seen
acting" that only one run supported). Both were corrected in the record.
Round 3 passed the record as it stood and left it open for one row that the
design named and that had not been run: the deterministic before/after row
(leave to a text terminal with the timer armed, lock and unlock through
logind, return). Round 4, after that row was run, passed the whole record.

Scope:
- source diff 49476adf..30e6645e against the approved design; the build
  bound to its commit;
- unit test results and the mutants, including the one that no test can
  reach;
- every figure of the target rows recomputed from the raw bus, probe and
  journal files (times from the monitors' own stamps);
- that a probe event of the timer without an event of the stage can only
  mean the stage was removed before it ran (by the code at 30e6645e);
- the wording of the limits against what was measured.

The round on the published stack (README, Tests) was run after round 4 and
was not read by the verifier.

Nothing was reproduced on a test machine by the verifier.
