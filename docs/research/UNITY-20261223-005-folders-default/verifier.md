# UNITY-20261223-005: verification

Result: PASS WITH NOTES (REVIEWED) (independent verifier, 2026-12-28, two rounds). No change of code was asked for. The notes of
both rounds are answered in the card, the changelog and the test record.

Scope: the Verifier reviewed the source at cf91d44, both builds, the card, the PATCHES entry and the raw output of the
first-build rows; it reproduced nothing on a machine, and the rows on the release build were not confirmed from raw output.

After that review the block on the release build was run again and its full output kept (gate/final-install.txt,
gate/final-login.txt). It was read by the coordinator, not by the Verifier.

Notes of round 2 and what became of them:
- no raw output for the rows on the release build: run again, output in gate/;
- the card named Nautilus among the programs that lose folders; the cache is sorted by name, so Nautilus was never first: corrected;
- no raw file for the rows in Cinnamon, Xfce and without Nemo's desktop file: run with the release build, output in gate/;
- the output of the uncounted tries was not kept in full: said so in the test record;
- the branch had no remote ref: pushed before the gate.

Not checked by the Verifier: ubuntu-unity issue 126; Ubuntu's own patches to GLib.
