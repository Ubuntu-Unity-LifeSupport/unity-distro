# UNITY-20261225-001: verification

Result: PASS (independent verifier, 2026-12-25, two rounds). The first
round, on commit 64cabe7, was INCOMPLETE; the second judged 08633d7. The
commit after it (a version check for our own index, two sentences of
limits, one test) was not judged by the verifier.

First round, by the verifier's own fixture files and strace:

- right on the normal path: the carried entry level, past, stale and
  older than the base; one alert per key and no repeat; the failure streak;
  without `--alert` no file is written and only dpkg is executed; a live
  run gave the three expected alerts and none for xorg-server; the unit
  files verify; the docs' statements about the existing xorg-server watch
  and about Debian's three changelogs (8, 4 and 3 entries above our bases;
  the only one naming a CVE is lightdm 1.33.1-5) hold;
- wrong on failure paths: a crash ended in exit status 1, which the unit
  counts as success; the early exits never reached the failure streak; the
  `since` guard did not notice a rebase onto another base; a MOVED row's
  key joined every pocket and ignored a newer -proposed upload; a source
  name with a space or a `since` with a trailing newline passed the file's
  check; the streak had no lock; the unit named a target the user manager
  does not have.

Second round: all of these fixed as described; its fixtures re-run; four
mutations of a private copy (the base comparison removed from the guard, a
crash returning 1, early exits not counted, the key joining all versions)
each caught by the tests; a live run as before.

What it says can still end without an alert, and what was done:

- a later version of ours on the same base is believed by the guard; if
  that release dropped carried patches, only the release verifier's check
  of the entry catches it. Left; said in the script's text and in the
  process document.
- a malformed version in our own Packages index was compared as "not
  newer". Fixed after the round: such an index is refused, exit status 2.
- a source that Debian has removed is not compared. Left; said in the
  script's text.

Not checked by the verifier: the lock under real concurrency, the units
running under systemd, the docs changes of the second commit beyond the
unit's comment.
