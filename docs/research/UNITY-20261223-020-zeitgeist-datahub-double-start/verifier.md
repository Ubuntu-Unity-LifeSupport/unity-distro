# UNITY-20261223-020: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-24, two rounds). The
first round was INCOMPLETE: the patch review had found that the changelog
had lost the package's history, the package was built again while the
verifier read, and lines of the test record had no raw file. The second
round checked the corrected commit and the second build.

Scope:
- source diff 7b250e7..8e5a28f; the changelog's history complete;
- both builds bound to their commits; the two debs differ only in
  changelog.gz and the Installed-Size field; against the published +unity14
  only the two drop-ins, the changelog and the version differ;
- the drop-in's syntax (systemd-analyze on copies) and the escaped directory
  name of the restart drop-in;
- the target rows against their raw captures, the screenshot, and whether
  the event check can report a logged event wrongly;
- the statements about zeitgeist's code, the journal counts and what users
  are told;
- what the update does without zeitgeist or without its datahub package.

Nothing was reproduced on a test machine by the verifier.
