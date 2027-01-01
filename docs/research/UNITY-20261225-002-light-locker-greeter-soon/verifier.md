# Verification of light-locker +unity10 (UNITY-20261225-002)

Result: **PASS** (REVIEWED). Independent reviewers, 2026-12-25 to 2026-12-30, several looks, read only; no virtual machine, nothing built. Implementer: B.

- Code: the five patches read line by line in the looks before 2026-12-30.
- Gate build: commit, tree, log and package hashes agree with the manifest; 9 of 9 test programs. The last build was made after the last look, for changed words only; its two programs are the same byte for byte as those the reviewer had compared (checked by the implementer).
- Rows of 2026-12-30: counted again from both buses and the kernel's record of console switches. One or two requests to the display manager per run as the row asks for, no second lock after an unlock, no stall; from the return to the login screen 1.90 to 3.33 s in the block of 25, in the middle 2.65 s.
- Conditions: words of changelog, card and records. Done; the last wording was not looked at again by the reviewer.

Not checked: LightDM's own log of 2026-12-30; the short rows of 2027-01-01, which came later; real hardware. The rows were run by the implementer and not repeated.
