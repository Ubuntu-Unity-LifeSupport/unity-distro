# Independent verifier: UNITY-20261229-007, indicator-datetime +unity4 (`7c6418c`)

Verdict: **PASS**, with low findings that do not touch the package's behaviour.
Second pass, 2026-12-29, after 18:32Z, on the builder, documents at `22ff7ed2`. Read-only, no builds, no VM.
First pass (17:45Z, documents at `1c1c2b7d`): INCOMPLETE; code, tests and build without a blocking defect, but four groups of statements without a record, one complete pass left out, the cold start owed.

## 1. Findings of the first pass
| | State now |
|---|---|
| F1 no record | repaired: `first-seen-170843.png` shows 15:08 (the true time only by the file's name); rows.txt has first labels (UTC for 0.04 to 0.05 s, 3 of 3), two minutes of watching, cold start journal (82.3 s to 102.2 s = 20 s) |
| F2 pass left out | repaired, see 2 |
| F3 "for good", "whole session" | repaired in the card and PATCHES. The package's changelog still says "for the whole session"; see N1 |
| F4 "Connection timed out" | repaired: explained in the card, the cause given as "most likely" |
| F5 not covered paths | repaired: both named in the card |
| F6 GLib minimum 2.58 | open on purpose, for the next change; no effect in resolute (2.88.0) |
| F7 script names | repaired; only the comment in line 2 of `first-label.sh` still says `first.sh` |
| F8 crash "seen once" | reworded, with a task number; see N4 |

## 2. Counts, from gate/rows.txt
- +unity3 15 of 144: 4 + 2 + 5 + 4 (lines 8, 11, 30, 109). Agrees.
- +unity4 0 of 144: lines 17, 19, 81, 82; deb `25c8928c...` = manifest. Agrees.
- Retry only 1 of 72: lines 41, 43. Agrees.
- Every line "36 restarts" in the file is now counted. Two passes without that line (line 31; lines 110-112) are left out, as the rule says; both had wrong clocks, all +unity3. Passes that never got into the file cannot be seen from here.
- Lines 102-138 are marked "copied from the output of the session"; they cannot be checked against the machine. They are consistent in themselves (times, offsets, epoch values against labels).

## 3. Old source with the new tests
- Source: `git diff 9a00446 d2cfd0f` has nothing under src/; only tests/, debian/changelog and debian/control (python3-dbus, python3-gi). `git diff 7c6418c d2cfd0f` is only `src/timezone-timedated.cpp`. Five files in the tar.gz equal the commit; the tar.gz's sha256 stands in the log.
- Log sha256 `8aded31f...` = the gate file's; all its lines are in the log.
- `DefaultTimezone` fails for the card's reason: start value "Etc/Utc" instead of "America/New_York", also after waiting 1 s.
- `TimedatedLeavesFirst` fails at the unanswered call (NoReply): the old code only writes a warning, and the test fixture makes warnings fatal (`tests/glib-fixture.h`, line 55), so the program aborts there. The check of the zone was not reached. By reading it would fail too, as nobody asks again. N2.
- Others: 28 of 29 test programs passed; inside test-timezone-timedated the four older tests passed. `Status: attempted`, as expected with a failed test.

## 4. Cold start
- +unity4, one start: label 20:06 with local 20:06 from its first appearance, next change 20:07. timedated had ended itself 22 s before the clock started and was up again 5.5 s after it.
- Not shown: the label is looked at about every 50 ms, and the +unity3 flash lasts 40 to 50 ms, so a flash can be missed. This matters for "+unity3 right, 1 of 1": it is no evidence that UTC is not shown there, and the card's "Cause" says it is, at every start. For +unity4 the start value itself is the system's zone (rows "first label", "masked"). N3.
- Not in the record: the installed version at that start; the test unit is not in tests/; no link between the epoch times of the label and the kernel times of the journal.

## 5. Build, unchanged
sha256 of the log and of all 6 artifacts in build/ = manifest; source commit `7c6418c`; 29 of 29 tests; lintian's one error is also in +unity3's log. build/ is not committed yet; `.gitignore` leaves out the .deb.

## 6. Open findings, all low
- N1 The changelog's "for the whole session": watched for two minutes, by reading true if nothing asks timedated. Not worth a rebuild.
- N2 Say in the card that the old source stops the first test at the warning, not at a wrong zone.
- N3 Say in the card that the cold start label was read every 50 ms; add the test unit to tests/.
- N4 "one crash in seven power-offs" (card of UNITY-20261223-008) has no record in docs/; the task board has UNITY-20261229-008 with the crash of 11:24Z, without the seven.
- N5 F6 and the comment in `first-label.sh`.

Public text, changed lines and the picture: no personal data beyond what docs/ already has, no quoted correspondence, no security recipe.

Not checked: the test machine; Ayatana's code and the Launchpad bug (no network); the retry-only deb (no manifest); how often the cause shows in real logins (the card says it is not known).
