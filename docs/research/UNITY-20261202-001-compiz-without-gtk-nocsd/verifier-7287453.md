# Verifier re-checks: gtk-nocsd 4.8-1+unity7, sources 3be7f2e and 7287453

Independent Verifier, 2026-12-12, after the first report (verifier-de51f57.md). It reviewed code, logs and build
artifacts only and touched no VM.

## Re-check of 3be7f2e (~22:00Z): PASS

- The compiz-case environment check can now fail. `run-inert.sh` unsets GTK_CSD itself and passes LD_PRELOAD only
  to the loader (`timeout … env LD_PRELOAD=…`), so nothing in the parent chain has the library preloaded. An active
  constructor in the child would print `ENV GTK_CSD=0` and fail; logs/08 shows that failure, caused by the library
  being active one level up in `timeout` (1a44e41).
- The owner's explanation of the 1a44e41 failure is supported by logs/08 and the code.
- Provenance held: manifest commit and tree, 9 artifact hashes, `.debian.tar.xz` equal to `git archive 3be7f2e
  debian`, library 6cf84430… in both the de51f57 and 3be7f2e debs, installed deb and library hashes in logs/10,
  changelog trailer UTC before the build start, commit authorship. Patch 0003 unchanged.
- Findings, not blocking:
  1. The touched control tested only negations, so it passed when the child printed nothing (logs/08 shows such a
     run). Fixed in ff00a32: both controls require the changed values, and the touched run requires the "inactive
     in compiz" line.
  2. The environment was checked only before `gtk_init`. ff00a32 checks it again after the GTK calls (ENV-END).
  3. The README did not say the unpatched library also fails the new GTK_CSD comparison. Added.

## Re-check of 7287453 (~22:25Z): PASS

- Every case can fail for its own reason: `env_same` matches whole lines exactly, and a missing line is a mismatch.
  - The compiz case checks ENV and ENV-END for both variables, plus the "inactive in compiz" line and the plugin's
    exit status.
  - The not-compiz control requires `ENV GTK_CSD=0`.
  - The touched control requires the "inactive in compiz" line, `GTK_CSD=touched` and `LD_PRELOAD=touched`.
  No grep, quoting or `set -u` path lets a check pass without its line.
- The sbuild log matches these claims and ends "Status: successful". Patch 0003 is unchanged since de51f57.
- Provenance:
  - The manifest's source_commit and tree hash are those of 7287453, and all 9 artifact hashes match.
  - `.debian.tar.xz` is identical to `git archive 7287453 debian`.
  - The library is 6cf84430… in all three debs.
  - The changelog trailer is 22:06:23 +0000, before the build start at 22:06:34Z.
  - ff00a32 and 7287453 are by NeiroNext, with Assisted-by and no Signed-off-by.
- logs/12-15:
  - The installed deb is 91a656ec… and the library 6cf84430…; dpkg -V is clean.
  - SIGSEGV is not caught, and compiz has no watcher.
  - logs/15 supports the crash claims.
- Findings, all wording, fixed in the card and PATCHES:
  1. "shown by G5 in the build (3be7f2e)" should name 7287453.
  2. "No GTK-NoCSD frame is on the stack" should say "in frames 0-7", since logs/15 has only those.
  3. "12 s after it started" was approximate: the crash came 13.6 s after systemd's "Started".
  4. PATCHES said only the test changed after de51f57; the changelog changed too.
