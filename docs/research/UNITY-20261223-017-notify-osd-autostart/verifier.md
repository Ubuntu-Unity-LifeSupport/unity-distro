# UNITY-20261223-017: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-23, two rounds). The
first round found the package sound and the test record incomplete; rows were
run again and the record was corrected before the second round.

Scope:
- source diff 8bea43c..01b7d1e (packaging only);
- the built package against the published +unity1: the new autostart entry,
  version and changelog; the program's code and data sections are identical;
- binding of the tests to the publication build (sha256 taken on target);
- the target rows against their raw captures and screenshots;
- conffile behaviour on upgrade, downgrade and purge, tried again with test
  packages;
- the public wording.
