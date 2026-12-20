# UNITY-20261220-004: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-20; private
round); one note on the test harness was resolved before publication
(ut/make-chroot.sh named a draft commit; the tested files equal the code commit).

Scope:
- source diff a5c6572d..401b99e4 (the session controller's handler for a logind lock request, its unit tests, changelog);
- the unit tests and the four mutations in ut/, and that the tested sources equal the code commit;
- binding of the tests to the publication build (the build manifest, the deb hashes, the library the running Unity has loaded);
- target tests: dialog then lock on an unlocked session, with and without a log-out inhibitor; a dialog requested while locked, five times, once after a suspend; a lock requested while the session is not active;
- the public wording of the changelog, commit messages, PATCHES and this card.

The detailed records are held privately by the coordinator.
