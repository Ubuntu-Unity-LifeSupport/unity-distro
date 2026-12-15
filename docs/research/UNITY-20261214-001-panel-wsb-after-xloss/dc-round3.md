# Design Challenger, UNITY-20261214-001, round 3 (2026-12-15)

**VERDICT: APPROVE (R1 plus R1b).** Every round-2 point is met.

**Conditions for the patch** (they do not block coding):
1. **DESIGN wording.** `list-units --all` lists every unit in memory, including not-found and masked ones, not only
   loaded units. The `|| true` is what makes it safe. Test 8 must include a not-found unit that is still in memory.
   (DESIGN corrected.)
2. **Placement.** Keep the reset loop after the existing stop of graphical-session.target, and say in the patch that
   units active in the old session are reset as well.
3. **Quoting.** Quote `"$unit"` in the show and reset-failed calls, because the escaped autostart names contain `\x2d`.
4. **The PartOf check** stays inside a `[ ]` test, so a failed `show` does not trip `set -e`. A unit with several
   PartOf targets is skipped; that is acceptable, and the patch notes it.
5. **Cost.** One `show` per inactive unit. If session start is measurably slower in test 1, batch the calls.
