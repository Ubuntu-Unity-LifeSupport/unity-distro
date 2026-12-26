# Verifier: UNITY-20261226-001

Result: PASS WITH CONDITIONS on the first reading (2026-12-26), then PASS on the corrected card. The four conditions
were about the card's wording: three are taken in the commit that adds this file, the fourth (how much the card
says about the measuring row) is the coordinator's decision. Nothing against the fix or the before and after counts. Review status
REVIEWED: the verifier operated no VM; all rows from the test machine are the implementer's.

Recounted by the verifier from the task's records:

- The patch: `git diff 4d7ead5 b7ad8f8` touches only `src/window.cpp` (+23 -4, all inside
  `PrivateWindow::reparent()`) and `debian/changelog` (+17). Every return after the server grab now releases it; no
  double free and no use of the list after a failed call. Changelog: additions only, dated in UTC.
- Before (+unity3): 6 failed questions inside the function in 3 runs, each followed by a new compiz process; 6
  abort lines and 6 dumps in the journal; each abort inside the function (entries minus returns).
- After (+unity4): failed questions in runs 2, 5, 6 (two) of the first series and run 4 (two) of the second, none in
  the other six; each followed by the function's return in the same process 0.7 to 5.4 ms later; one compiz process
  in every line of all ten traces; 0 aborts and 0 dumps in all ten runs. Three of the six beside a load build,
  three after it had ended.
- The tracer's attribution: a flag per thread set at the function's entry and cleared at its return; in the before
  the six printed failures match the six aborts, so none was missed.
- Installed build = gated build: the six hashes equal on the builder, on the test machine and in the manifest.
- Regression rows: 26 steps with the same active window in 26 of 26; ten steps differ by one untitled entry. The
  second script's records are equal once ids, the settings title and the transient entry are set aside. Pictures
  looked at: frames and buttons present, four launcher icons, no frameless window, no leftover icon.
- Plain loops: 4 x 200 before and 4 x 200 after, 0 aborts; three more loops on +unity3 not counted; "quiet" and
  "loaded" not exact at the edges for two loops.
- Build: the gated build ran 1439 of 1439 tests; the first gated build failed on
  `CompTimerTestCallback.TimerOrder` only; of six builds that test failed three times (once on this source, twice
  on the unchanged one) and passed three times. All 24 binary names are already published.
- Lock rows: both records support "locks, unlocks with the password, stays unlocked".

Conditions, taken: the sentence about the next entry of the function after a failure (true for three of six, the
other three returned early without reaching the questions; the trace does not say by which way out); "the same line by line" for the second regression script; the stack
comparison record on the test build (only its last lines kept); what the regression row did not run; two logins,
not one per row; the wording of when the timer test failed; the loops not listed; the key into the active window
after a survived failure and the readings before the first series named as owed or not kept.

Not covered by anyone: real hardware; a second monitor; tooltips; the two ways out of the function that no
ordinary program reaches (read only).
