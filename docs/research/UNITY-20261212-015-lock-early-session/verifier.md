# UNITY-20261212-015: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-20; private
round); notes on the test record were resolved before publication.

Scope:
- source diff 06263f3..526badd (Xsession.d launcher, lock fallback);
- the privileges and inputs of the root service, and the signals it
  accepts;
- binding of every test to the tested build, and of the publication
  build to it (the sources differ only in the changelog date);
- target tests with light-locker (and Unity for an ordinary lock
  request), password login and a cold boot with autologin, suspend,
  user switching, the dialog case, everyday locking, and the package
  transition from +unity10;
- the public wording of the changelog, PATCHES and this card.

The detailed records are held privately by the coordinator.
