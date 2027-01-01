# Verification of unity +unity33 (UNITY-20261223-004, part 1)

Result: **PASS** (REVIEWED; first verdict PASS WITH CONDITIONS, the conditions taken in by the implementer afterwards, not looked at again by the reviewer). Independent reviewer, 2027-01-01, read only, no virtual machine, nothing built. Implementer: B.

- Code: the function that runs the two tools was tried in dash and bash with stand-ins (success, exit 7, a segmentation fault, fails once, two different codes, a missing file, an empty profile). With the session open the script goes on and prints the right codes; with the session locked or its state not known it ends at the first failure as before. The line in the lock guard, by reading: no realistic way found in which it gives up a session that is still locked.
- Gate build: commit, 14 artifacts, log and the three nux packages agree with the manifest. Against +unity32 only unity-lock-guard and compiz-profile-selector differ in code. The package build runs no unit tests.
- Rows: counted from the journals; each failing row shows the failure it names and the result in the card. The password login on +unity32 lasted 5.46 s.
- Conditions: words of the card; the ten low-graphics rows of December did not need the tool (repeated on 2027-01-01, see the card); the ordinary login was still running and was read by the implementer. The reviewer asked for the raw records of the three guard rows in the repository; they are kept outside it, the card names the results.

Not checked by the reviewer: the running machine; a tool that hangs; the real crash in the profile tool; the rows that came after the review (low graphics, two faults at once).
