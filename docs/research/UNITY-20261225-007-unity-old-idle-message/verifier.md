# UNITY-20261225-007: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-26, three rounds).
Rounds 1 and 2 were FAIL on statements of the written record only, not on
the code and not on a row's count: every count and time of the test table
recomputed from the bus logs matched in round 1. Corrected in the record:
the range of the session manager's delay (it had been given for one form of
return only); a sentence on the second run of the unit tests that said more
than the files carry; the description of the defect's runs (one run without
a key ended in a lock on a new idle message); the version named for part of
one "before" row; the remaining way to a blank at a return, which the
record had not named, and that a lock request can follow on it. Round 3
passed the record as it stands, with no item to fix.

Scope:
- the source diff 8786fe5a..fbfc7bc7 against the approved design: the
  settle time, the question and its timeout, the answers "not idle", "no
  answer" and late, the bound of the rounds, that unity never un-blanks,
  that Unity's own lock screen and the legacy mode are unchanged;
- a search for a way in which a user who is away would not be locked, and
  for a way in which the old blank can still happen (one found: README,
  "What it costs");
- unit test results, the mutants and the sanitizer run;
- every figure of the target rows recomputed from the raw bus logs and the
  journal lines (times from the monitors' own stamps), the hash lists of
  the raw files, the versions in the run headers;
- the costs and limits against the code, among them what happens when the
  session manager's "no longer idle" comes later than the 3 s.

The short form on compiz +unity4 and the check of the state the release
gives (gate/target-test.txt) were run after round 3 and were not read by
the verifier.
