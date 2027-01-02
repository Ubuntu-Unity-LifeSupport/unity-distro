# Verification of nux +unity4 (UNITY-20270102-004, -009, -010)

Result: **PASS** (REVIEWED). Independent reviewer, 2 January 2027, two rounds, read only, nothing built or run, no virtual machine. Implementer: B. The coordinator read every difference as well.

- Round 1, `37c25bb`: PASS WITH REMARKS. A late answer to the first drag could end a second one; the deletion of the property had no test; the timer could outlive the display; "every drag from a Qt program" was too much. All taken in.
- Between the rounds, the coordinator: an answer that comes after nux has given up waiting must not count for the next request. Taken in, with a test. The coordinator's second point, a first drag whose end is never told when a second begins, cannot come about with the mouse; the reviewer confirmed it by reading.
- Round 2, `a697040`: PASS WITH REMARKS, no fault in the code. Taken in: the late source in the test waits 5 s instead of 3, and the wording "could be taken". Left: deleting the property before asking can disturb a transfer in pieces that was given up, with one refused drag as the worst.

`0920a9a`, the released source, has the same library code as `a697040`. The symbols and headers were compared by the reviewer from the packages of the first trial build.
