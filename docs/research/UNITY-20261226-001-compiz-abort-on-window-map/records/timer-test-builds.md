UNITY-20261226-001: what ran during the two test phases of the gated build (for the card's sentence about load).
- First gated build (PID 1891791, 03:15:53Z-03:32:11Z, FAILED on CompTimerTestCallback.TimerOrder, 1 of 1439): test phase
  about 03:29-03:32Z. Builder load 4.2 at 03:29:21Z. On target: our PrintScreen loop p3 (a press every 1.5 s, the session's
  handler running gnome-screenshot) from 03:29:22Z to 03:35:15Z. On target2: rows of another task without load.
- Second gated build (PID 1910928, 03:32:46Z-03:50:30Z, PASS, 1439 of 1439; TimerOrder OK in 6156 ms): test phase about
  03:46-03:48Z. On target: nothing (the loaded PrintScreen loop p4 ended 03:45:29Z). On target2: light rows of another task.
- The same test passed (6191 ms) in the build of the unchanged source that ended 03:12:42Z.
- Second load build, unchanged source (PID 1944400, 03:55:45Z-04:11:01Z): FAILED on the same test (4412 ms); its test
  phase (about 04:09-04:10Z) fell into our traced after run 4 on target.
- Third load build, unchanged source (PID 1964492, 04:17:13Z-04:34:36Z): PASSED, 1439 of 1439; its test phase (about
  04:30-04:32Z) also fell into our traced runs (ag run 3 ended 04:31:02Z, run 4 began then).
So of five builds the test failed twice, both times while a row of ours drove target, on changed and on unchanged
source once each; it passed three times, twice with target quiet and once with a traced row running. Not "exactly when".
- Fourth load build, unchanged source (PID 1996540, 04:47:21Z-05:03:15Z): FAILED on the same test; its test phase
  (about 05:00-05:02Z) fell into our loaded PrintScreen loop on target (04:59:59Z-05:05:56Z).
Six builds in all: the test failed three times (once on the changed source, twice on the unchanged), each time while a
row of ours drove target; it passed three times (twice with target quiet, once with a traced row running).
