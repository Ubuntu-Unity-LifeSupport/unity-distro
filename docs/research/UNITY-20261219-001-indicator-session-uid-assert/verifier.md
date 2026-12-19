# UNITY-20261219-001: verification

Independent verifier, 2026-12-19, on indicator-session 17.3.20+21.10.20210613.1-0ubuntu5+unity3
(source `d6acebc`, diff `b445fca..d6acebc`: src/backend-dbus/users.c +71 -9, debian/changelog).

**Result: PASS (REVIEWED).** No blocking finding; seven non-blocking notes, listed below with how each was resolved.

Verified:
- GLib behaviour the patch relies on (gio/gdbusproxy.c): the cache is emptied with an all-invalidated
  g-properties-changed when the owner vanishes, and refilled by GetAll with a new signal when one appears.
- Handler lifetime: both handlers of a record are disconnected in user_record_free before the proxy
  reference is dropped; records are freed on replacement and in dispose. No handler outlives its record.
- Re-entrancy: on_user_properties_changed stops iterating right after it emits; the consumer
  (service.c add_user) only reads and schedules an idle rebuild.
- Uid: type checked, values above G_MAXUINT rejected; no phantom record under uid 0.
- Other readers: my_activate_user already handles a NULL user name; untrack_user and on_user_changed
  use only the object path. The diff comments only new code.
- Changelog: version, distribution, trailer as in +unity2, date in UTC.
- Build: manifest source_commit d6acebc, tree hash equals `d6acebc^{tree}`; all artifact hashes match;
  the tested deb's sha256 (4f962fdf...) matches the manifest; the source tarball equals `git archive d6acebc`.
- Unit runs: users.c identical (sha256 e737cb43...) in every fix commit and scratch commit; fail-before
  aborts at users.c:583; the no-handler run fails at test-users.cc:330; the fix passes 11/11.
- Target runs: the claims of U3-T1/T2, R1, R2, S1 and S3 match their logs.
- Public wording: no correspondence, passwords or recipes; the reproduction needs root.

Findings (non-blocking) and how they were resolved:
1. U3-P1 was not a clean +unity3 poweroff (the stopped service was the old process; the count of 6 is the
   earlier +unity2 runs). gate/target-test.txt now counts U3-P2 and a further +unity3 poweroff instead.
2. The Logout in Test Two's background session (U3-L1) was missing from the gate record; now stated,
   with +unity2 not checked for it.
3. Switch Account from Unity's lock screen was in the scope but not run: run afterwards (LS1-LS3,
   gate/target-test.txt item 4).
4. The README's test plan still named a unit test run by dh_auto_test; rewritten to the tests as run.
5. "rebuilt when its cache is emptied or refilled" overstated the emptied case (the service keeps its
   entry). The PATCHES row and README are reworded. The changelog line is kept: rewording it would
   change the deb after the target tests for no change in behaviour.
6. README said the uid is "compared as guint64" and cited users.c:394 loosely; corrected (range check,
   then guint; the seat filter at users.c:394 in b445fca).
7. The double password prompt was attributed to light-locker by reasoning only. A fixed sequence was
   then run on the published +unity2 and on +unity3 (evidence/dp-check.txt): one unlock at every step
   on both; the one double prompt followed a history that cannot be replayed on +unity2.
