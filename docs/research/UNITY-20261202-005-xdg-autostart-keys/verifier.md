# UNITY-20261202-005 / UNITY-20261202-004: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-22; private round); the notes on the card's evidence were
resolved before publication (fixture and journal evidence added, capture artifacts explained, wording).

Scope:
- source: cinnamon-session f7c04b8 on 4cf58c2 (the quilt patch against its applied-tree commit, the whole series
  applied and compared), unity-session 4be6ea4 on d6bcf9c; code review against the design (rule, generator, session
  conditions, GNOME fallback scope, the moved session lookup and condition parser);
- builds: manifests, tree hashes and artifact checksums, the meson test in the build log, the generator and the session
  key and dependency in the debs;
- installed state on target: versions, installed files against the debs, no stale mapping in the running session
  manager, the drop-ins and the units they skip;
- the card's results against the captures in target/;
- the public wording of the card, changelogs, commit messages and the patch header.
