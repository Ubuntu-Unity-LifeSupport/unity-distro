# UNITY-20261222-014: verification

Result: PASS (REVIEWED, PATCH_CORRECT) (independent verifier, 2026-12-24,
three rounds). The first round was INCOMPLETE for the records only: a
probability stated more strongly than the evidence allows, two numbers of
the lost boot without a raw line, and rows of the test record without a kept
output. The second round judged the corrected records (commit 5863c5b). The
third judged the reworded changelog entry (source 1ea1bae) and the third
build, which is the gated one.

Scope:
- an own recount of all raw probe files with the verifier's own script
  (thread id against the manager's pid; the trace's empty process column
  not used): +unity13 60 sessions, 26 handler calls, 4 off the main thread
  (sessions 006, 038, 041, 048, all "dconf worker"), 284 `end_phase()`
  calls, 3 off the main thread, all in session 041 (0.197 s after the main
  thread's call); +unity14 60 sessions, 21 handler calls, 21 calls of the
  main-thread part, 369 `end_phase()` calls, none off the main thread. The
  tarballs against their sha256 lists, and the lists against target's files;
- the probe addresses against the debug package, the build id, the
  installed binary against the deb;
- the per-session lines for abort lines and the new warning; target's
  journal and /var/crash read for the same;
- the patch by reading the patched tree: the phase counter, the handler's
  work after dispose, the bus reference in `main()` on every path, no other
  connection callback that could arrive on another thread, what the unit
  test tests;
- changelog diff (13 lines added, none removed), manifest, sbuild log, deb
  hashes;
- the lost boot against builder's and target's journals;
- both probability statements.

Nothing was reproduced on a test machine by the verifier.

Third round, after the changelog entry was reworded as the verifier's
remark asked and the package was built again:
- the diff 1136282..1ea1bae touches only the +unity14 entry of
  debian/changelog and its trailer; against f7c04b8 the changelog has 14
  lines added and none removed; the new wording says no more than is shown;
- the third build is bound to 1ea1bae; its deb hashes equal the manifest,
  the test record and the files installed from on target; the unit test ran;
- the comparison with the tested build, by the verifier's own commands:
  cinnamon-session differs only in changelog.Debian.gz;
  cinnamon-session-common in changelog.Debian.gz and in the tIME chunk of
  four PNG files; the debug package in no file; control files and
  maintainer scripts only in the md5sums lines of those files; the session
  manager's binary is the same file in both builds and on target;
- the rows on the gated build against their raw files;
- the slow boot: 101 s from the autologin to the manager's first line on
  that boot, 23.8 s on the next, no lockup line. "Not explained" is fair
  and does not block; the input-method lines cover about 50 s of the 101 s.

Left with the record, not blocking:
- The series on +unity14 is weak evidence by itself (between 3 and 36 in
  100 by chance), and the queued path and the warning never ran in the real
  session manager. That the fix ends the abort is an inference; the abort
  was never reproduced. (The changelog said "no longer aborts" at that
  point; it was reworded for the third round.)
- The fallback path (the signal arriving off the main thread), which the
  new order in `main()` makes unreachable: a call queued after the main
  loop has ended never runs and keeps a reference on the manager;
  `g_object_ref` from the other thread can race the main thread's last
  unref; GDBus's exit-on-close follows in the other thread before the
  queued call runs; the helper could run inline in a thread that owns no
  context while no main loop runs (not reachable for "closed").
- "At 9 min uptime" in the smoke row has no time in the smoke files; the
  header of raw/rows-read-again.txt says "about 16:50Z" and its own stamp
  is 16:44:31Z.

Not checked: the count "3 of 139"; the search for existing fixes; the
mutant runs beyond their output file; that the two builds are
byte-identical; the build id of the managers during the series (only the
current one); the display manager's log on target (root-only; its lines are
in the raw file); the second test machine.
