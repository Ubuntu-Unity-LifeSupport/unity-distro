# Design Challenger, UNITY-20261214-001, round 2 (2026-12-15)

**VERDICT: REVISE. R1 is approved; R1b needs one more revision.**

- **Round-1 conditions:** all met.
- **R1b defect 1.** The existing `--state=failed` loop never resets anything. `list-units --no-legend` puts a `●`
  column in front of failed units, so `cut -f1` yields `●`. The owner verified this on builder (systemd 259). Use
  `--plain` and awk.
- **R1b defect 2.** "Whatever its state" needs a firm source of names. Resetting a unit that is not loaded fails, and
  under `set -e` that would abort run-systemd-session. Use `list-units --all --plain --no-legend`, which lists loaded
  units only, plus `|| true`.
- **Scope.** Limit the reset to `--state=inactive,failed`. Resetting active units clears NRestarts and the restart
  back-off and hides old results.
- **reset-failed clears the start limit** in any state (`unit_reset_failed()` → `ratelimit_reset`). This is from the
  DC's memory of the source.
- **Record the remaining race.** An activation that comes before the reset can still hit the start limit.
- **Tests.** Test 7 must include an inactive unit over its start limit. Add a parsing test with a failed and an
  unloaded unit.

**Owner's actions:** README section 2 has the `●` finding. DESIGN R1b is revised as above, and tests 7 and 8 are added.
