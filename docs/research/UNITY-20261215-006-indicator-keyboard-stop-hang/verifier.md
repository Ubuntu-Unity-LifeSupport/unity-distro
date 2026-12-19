# UNITY-20261215-006: verification

Independent verifier, 2026-12-19, on indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity5 (source `308699d`,
diff `5d6a8c5..308699d`: lib/main.vala -4 lines, debian/changelog).

**Result: PASS (REVIEWED)**, round 2 (commit 937fe74). Round 1 was INCOMPLETE.

Verified:
- Patch: only the 4-line `Posix.signal` block is removed, no comments added; `down()` stays in use
  (`handle_name_lost`); `Posix` has no other use in lib/; nothing else in the tree handles signals; the tests'
  `down()` belongs to another object.
- Changelog: version, distribution, urgency; trailer as in earlier entries; date in UTC.
- Root cause against GLib 2.88 gmain.c (`LOCK_CONTEXT` at 307, taken at 4746; prepare, query and check run with
  the lock held, poll and dispatch unlock); the choice of removing the handler over `g_unix_signal_add` (S1/S2).
- Mechanism reproduction: the test program copies the service's pattern; the probe signals only the program,
  once; 3 of 3 runs show B's signature, the controls end 3 of 3; the service is never targeted.
- Card wording: the service hang is stated as not reproduced; C's authorization is recorded.
- Build: every artifact's sha256 and size match the manifest in build-gate/ and packages/build-u5/; tree hash
  equals `308699d^{tree}`; the source tarball equals `git archive 308699d`; the package's test passes in the
  sbuild log; the tested deb's sha256 equals the manifest's.
- Target tests a, c, d, e, f against their logs.

Findings and how they were resolved:
1. (round 1, blocking) `kill -SEGV`: the log showed the old pid; the addendum now has the systemd and apport
   lines (apport took the core for about 4 s, then a restart); the gate says so.
2. Missing outputs (`nm -D`, `dpkg -V`): added to the addendum; the icon check is stated as screenshots not kept.
3. Stop counts 21/11 against 20/10 restarts: explained (one-second journal window).
4. Poweroffs: only one exercised SIGTERM; the +unity4 baseline (3 stops, 6 exits on X loss) is now evidenced.
5. PATCHES row: upstream status and "not reproduced on demand" added.
6. (round 2, non-blocking) L1's rejected first attempt: its reason (a space typed by Super+Space into the
   greeter) is now in the log.
7. (round 2) README test summary: test f and the logs added.
8. (round 2) A stray line in the addendum moved to lock-tests.txt.
