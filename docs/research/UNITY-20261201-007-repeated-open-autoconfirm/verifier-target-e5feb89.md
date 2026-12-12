# Verifier: release builds and combined target test, UNITY-20261201-007 / UNITY-20261201-006 (2026-12-12)

Final verdicts at branch HEAD e5feb89 (REVIEWED, not INDEPENDENTLY_REPRODUCED):
- **cinnamon-session 6.4.2-1+unity10 under UNITY-20261201-007: PASS**
- **unity 7.7.1+26.04.20260306-0ubuntu3+unity17 under UNITY-20261201-006: PASS**

Independent subagent; summary of its three passes. The source reviews are separate: verifier-fad7453.md and
verifier-e23e3905.md (PASS).

## Pass 1, at d701c1c: INCOMPLETE

The builds, the tie between the tested debs and the gated build, and the core -007/-006 evidence held. These rows
lacked recorded evidence:
- P7: no log.
- The non-interactive check: a hand-written result, in a reused boot, with a broken capture.
- T11: a "dialog back" screenshot identical to the one before the keys.
- T10: the late client's output was lost, and the poweroff time was a hand note.
- Lower findings: test conditions stated but not recorded; T1's wording; gaps missing from the board; the wording of
  UNITY-20261212-003.

## Pass 2, at b1deab3: INCOMPLETE

The reruns (logs/50-56, each in its own cold boot, session manager 63-67 s old, logs on absolute paths) close every
evidence gap. The -006 rebuild (build-unity17-006/) is byte-identical to the tested build: ten binaries, the .dsc and the
tar.xz, with the same commit, tree, chroot and libnux +unity3 packages. Still wrong, in text only:
- gate-csm/target-test.txt was stale.
- The new T11 reading ("first Open only after the late answer") contradicts cinnamon-session's 1 s query timeout,
  which opens the dialog, and the order was not captured.
- T10's "no second dialog" contradicts logs/55's timing; "no second Enter needed" is the supported claim.

## Pass 3, at e5feb89: PASS

The three findings are fixed:
- target-test.txt is rewritten; its full sha256 values check out against build-csm10/, and it cites logs/50-56.
- T11 now states only what was seen.
- T10 reads "no second Enter needed".
- The PATCHES unity row reads "Close forgets…".

Verified across the passes:
- **Manifests:**
  - commits fad7453 and e23e3905 with their trees;
  - chroot 20261210T000000Z (tarball sha256 matches);
  - every artifact hash;
  - the three libnux +unity3 extra packages, equal to the published pool.
- **Builds:**
  - both successful;
  - unity's lintian tags equal the published +unity16 build's;
  - the cinnamon-session build's clock step happened during dependency installation, and its debs are identical
    to the 2026-12-02 build.
- **Tested = gated:** every deb prefix in logs/21 and logs/50 matches.
- **Condition (c) and -006:** cinnamon-session's Close after the client cancel, and Unity's Closed (logs/25).
  A later external Logout(0) is shown, not confirmed (logs/26).
- **Rows:** T1, T3, T7, T8, T9, T12; the reruns P7 (logs/52), non-interactive (logs/53), T11 (logs/54) and T10
  (logs/55).
- **UNITY-20261212-003:**
  - the +unity16 control (logs/41) shows it is pre-existing;
  - the usability table matches logs/40-41;
  - the reach statement is accurate.
- **Restores:** logs/42 and logs/56.

Notes for the gates:
- The -006 gate runs from this worktree (packages/unity under it); C to confirm.
- The -006 target-test record must name the seven tested unity debs.
- Both gates must be made before 2026-12-17.
