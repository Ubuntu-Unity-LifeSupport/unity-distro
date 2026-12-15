# UNITY-20261201-010 / UNITY-20261202-003: verification

Result: PASS (independent verifier, 2026-12-14; private round with follow-up passes).

Scope:
- source diff 7731ca81..aad74fdf (lockscreen, Unity shell plugin, the lock guard and its user units, packaging);
- binding of every test to the tested build (cold boots, installed library checked against the package) and of the
  publication build to it (byte-identical binaries);
- the crash and lock test matrix on target and the change-specific tests, with builds lacking each part of the change
  failing as expected;
- the everyday regression suite against the published +unity19, with differences explained and pre-existing behaviour
  filed separately;
- packaging: new dependencies present and resolvable on a clean installation, the helper and its units in the package;
- the public wording of the changelog, PATCHES and this card.

The detailed records are held privately by the coordinator.
