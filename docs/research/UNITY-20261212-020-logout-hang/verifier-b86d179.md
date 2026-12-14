# Verifier, UNITY-20261212-020, unity-session 49.4+unity5 (source b86d179)

An ephemeral general-purpose subagent following `.claude/agents/adversarial-verifier.md`, read-only, with no VM
access. It reviewed the diff `b7c1280..b86d179` in unity-session, the card, the logs and journals, the three builds
and their manifests, the evidence JSON and the PATCHES rows.

## Round 1: INCOMPLETE (REVIEWED)

The package diff was found sound. Three record findings blocked a PASS:

1. **TEST_INVALID.** cb-summary.md said the new desktop arrived "in at most about 11 s". U5CB6 and U5CB7 had a
   25.4 s and a 25.6 s panel stop after the X loss, with the next desktop about 31 s after it. PATCHES row 1
   undercounted the panel stall in the same way.
2. **Missing proof.** The CB pattern, where the panel cap would fire, had not been run on the gated build b86d179.
3. **Stale evidence JSON.** build_manifest, chosen_approach, invariant and regression_test described only the unity7
   drop-in and the 128675a build.

## Fixes (meta d90a5e7)

- pkg/cb-xloss-phase.txt was added. cb-summary.md and PATCHES row 1 were corrected.
- The CB pattern was run ×5 on gate2 (pkg/gate2-cb*.txt, journals/journal-full-G2CB*). The panel was SIGKILLed at
  the 15 s cap in 3 of 5 boots, with no restart after the kill. The next desktop came +19.5 to +21.4 s after the X
  loss in those 3 and +5.2/+7.2 s in the other 2. unity7 was restarted 0 times.
- The evidence JSON was updated.

## Round 2: PASS (PATCH_CORRECT), REVIEWED (not independently reproduced)

- All three fixes were checked against the files and journals.
- The round 1 checks stand:
  - the unity7 drop-in in the gated deb is byte-identical to the one tested ×10 in the CB pattern;
  - the gated deb contains exactly the two intended drop-ins;
  - the lockscreen panel is not covered;
  - compiz and panel crashes are still restarted;
  - the diff is minimal (4 files, +41 lines).
- The remaining limits are stated honestly and left to UNITY-20261214-001 and -002:
  - the panel's restart loop and its synchronous D-Bus activations;
  - the lockscreen panel's 90 s stop;
  - the known limit of the window manager selection race.
- The package has no unit-test suite, so the live runs with per-run counts are the tests.
