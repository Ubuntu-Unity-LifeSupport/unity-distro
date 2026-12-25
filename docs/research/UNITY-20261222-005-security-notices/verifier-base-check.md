# UNITY-20261222-005: verification of scripts/security_base_check.py

Result: PASS (independent verifier, 2026-12-24, two rounds), for the script
as of commit 53b7555. The first round was INCOMPLETE; the script was
reworked between the rounds. Commit 14f1ea9, made after the second round
from its remaining remarks, was not judged by the verifier.

The script is a read-only tool: it reads our served Packages index and the
public Sources indexes of the Ubuntu archive (with `--debian` also Debian
unstable's), prints what it finds and takes no action.

First round, findings (by the verifier's own fixture files):
- an index that could be decompressed but was not a Sources index (an HTML
  error page, a text cut before the package) ended in exit status 0;
- a newer version in the release pocket alone was printed as OK;
- a version with `+unity` inside it and not as its suffix was never MOVED;
- an epoch on our side only hid a newer upload without a word;
- a malformed version in an index gave a false MOVED;
- no test had a source in two components.

Second round, on 53b7555: all of these closed on the same fixtures. An
archive's index is taken only if its size and sha256 are those listed in the
suite's InRelease; an index must parse as a Sources index; a malformed
version refuses the index; a newer version in the release pocket is MOVED;
`+unity` inside a version and differing epochs are BY-HAND. 19 tests
passed; a live run against the archives took 23 s and the hash checks
passed. Four mutations of a private copy were caught by the tests; two were
not (the sha256 comparison alone turned off, since the test changed the
size; a paragraph without Package or Version skipped instead of refused).

What the second round left, and what was done in 14f1ea9:
- BY-HAND ended in exit status 0, so a reader of the status alone saw
  "nothing moved": BY-HAND now ends in exit status 1.
- The two test gaps: a test with an index of the listed size and other
  content, and a test for the paragraph. 21 tests.

Declared limits, left as they are:
- The signature of InRelease is not checked: the check guards against a
  broken or replaced answer, not a forged archive.
- Files given with `--index-dir` are checked for their form only; one cut
  exactly between two paragraphs would be read as complete.
- Our own Packages index is read as it is; a file cut short would yield
  fewer sources (an empty one is refused).
- A fetch waits up to 60 s; there is no overall time limit.

Checked and found right by the verifier: no write besides standard output;
`dpkg --compare-versions` is called with an argument list, and versions
made to look like options or shell text executed nothing; requests are
plain GETs with a neutral client name and nothing about this project;
several versions of a source in one index, `~` in versions and a Source
field with its own version are handled; the two paragraphs added to
docs/TESTING.md agree with the script and with the signer's code
(`next_date`, 300 s).

Not checked by the verifier: the timeout path, the path without dpkg, a
change of InRelease between two fetches (by reading it ends in exit status
2), the CVE tracker link and the two Debian links, HTTP errors and
redirects from the live archives.

Whole test suite on 14f1ea9: 567 passed, 1 skipped.
