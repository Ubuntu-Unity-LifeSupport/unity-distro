# UNITY-20261223-001: verification

Result: PASS (independent verifier, 2026-12-23 and 2026-12-24, three rounds).
INDEPENDENTLY_REPRODUCED for the unit tests: the verifier ran the three test
programs and the eight variants with one fix taken away each, with the same
results. REVIEWED for everything from target. The first two rounds found
nothing against the package and asked for raw records and for corrections to
the test record; they were made before the third round.

Scope:
- source diff 09b428f..afb76a5, among it an outside author's commit taken
  unchanged;
- binding of the build to the commit (tree hash, the source tarball against
  the git tree, the packing against the published +unity19) and of the tested
  debs to the build;
- the unit tests, run again, also with each fix taken away;
- the target rows against their raw captures and screenshots;
- the statements about upstream, the outside author and what was found by
  reading against what was shown;
- the public wording.

Not verified by anyone here: the three defects on real hardware (a
touchscreen, a Bluetooth headset with PipeWire, a wireless mouse or
keyboard).
