# Design Challenger, UNITY-20261214-003, round 2 (2026-12-16)

## VERDICT

```text
APPROVE
```

DESIGN.md at 84de81a addresses every round-1 finding, and the new evidence supports the design. Option A, as revised, is the right layer, the smallest change that restores the invariant, and fails closed. Three conditions remain (C1-C3 below). None changes the design's layer or scope. Each can go into the implementation and its code review without a round 3, provided the owner records them in DESIGN.md before coding.

Card fields checked: DESIGN "The problem" (lines 5-24), "Facts for the lookup" (47-69), "Option A" (73-131), "B" (133-142), "What A must not touch" (148-154), "Tests" (156-187); README scope and section 1; logs/13-16; greeter-instance.sh.

## Round-1 findings: status

| R1 | Topic | Status | Where |
|---|---|---|---|
| 1.1 | Scope: normal panel and user list | Addressed | DESIGN 9-20; README scope paragraph; logs/10-12 |
| 1.2 | Greeter instance claim and Class guard | Addressed | DESIGN 53-54, 65-67, 87; logs/15:11, logs/16:22. The 4168038 reference is gone. |
| 1.3 | Which greeter target2 uses | Addressed | logs/14:1,5 (`greeter-session=lightdm-greeter` → lightdm-gtk-greeter); README section 1 corrected |
| 1.4 | Async pending counter; gnome-shell precedent | Addressed | DESIGN 44-45, 81-82, 99-102 |
| 1.5 | Seatless result | Addressed | DESIGN 91-92 |
| 1.6 | uid guard; fail-closed invariant | Addressed | DESIGN 88, 104-111 |
| 1.7 | Guest wording | Addressed | DESIGN 113-119; logs/13:2 `HasGuestAccount = false`, no guest-account script (logs/13:7-8) |
| 1.8 | Four files | Addressed | DESIGN 75-79 |
| 1.9 | Untouchables | Addressed | DESIGN 148-154 |
| 1.10 | Second-session wording; B cons | Addressed | DESIGN 121-126, 138-142 |
| 1.11 | Test matrix | Addressed | DESIGN 156-187 |

The new evidence confirms the round-1 concern behind 1.2:
- logind does treat a greeter session as the lightdm user's display session: `user/self Display: "c6"` (logs/16:25) and `"c5"` (logs/15:14).
- Without the `Class == user` guard, unity-greeter's indicator-session would have picked up seat0 and a session id it never had.
- The guard is necessary, and DESIGN.md:87 has it.

## Remaining conditions (non-blocking)

**C1. Gate the LightDM step on the logind step, so the greeter instance is unchanged by construction.**
- As written, step 3 (DESIGN.md:93-98) runs whenever XDG_SEAT_PATH is unset, whatever step 2 decided.
- For the greeter instance it finds nothing today only because LightDM does not list greeter sessions (lightdm src/display-manager-service.c:411-423, src/seat.c:662-667). Then `g_get_user_name()` = "lightdm" matches no session.
- Test 7 (DESIGN.md:175) gives the wrong reason: "no dm_seat (session/auto is class greeter)". The class check does not cover the dm_seat path.
- **Ask:** run step 3 only when step 2 accepted a session (class `user`, own uid), or at least only when step 2 did not see class `greeter`. Fix the reason in test 7 to match.
- This narrows the fallback further and fails closed. If logind fails, dm_seat stays NULL, which is today's behaviour.

**C2. State the env/lookup rule per pair, not per variable.**
- DESIGN.md:83 says "If XDG_SEAT (and XDG_SESSION_ID) or XDG_SEAT_PATH are set". That leaves open a mixed case: one of XDG_SEAT/XDG_SESSION_ID set and the other looked up. The seat and session id could then come from different sources and disagree. users.c:393-396 and guest.c:132-133 compare both against the same session list.
- **Ask:** treat {XDG_SEAT, XDG_SESSION_ID} as one pair. If either is set, use the environment for both exactly as today and skip the logind lookup. XDG_SEAT_PATH stays independent.

**C3. Fix the greeter-instance environment evidence before using it as the baseline for test 7.**
- logs/16:19 shows `/home/mike/p1/greeter-instance.sh: line 12: /proc/12889/environ: Permission denied`. That is a bash redirect error. The script committed in the card reads with `sudo cat` (greeter-instance.sh:12), which would give a `cat:` error instead. So logs/16 came from an earlier version of the script.
- The two `env:` lines (logs/16:20, 26) are empty because the read failed, and the second block has no `indicator-session-service pid` line before it.
- So "Its environment has no XDG_SEAT* at all" (DESIGN.md:66-67) is not shown by logs/16 directly. It is supported indirectly:
  - with XDG_SEAT=seat0 set, users.c:393 would have counted mike's seat0 session 47 (logs/16:7), and `logged-in-users` would not be `[]` (logs/16:37);
  - so XDG_SEAT is absent;
  - and with the class guard and C1, the design is safe either way.
- **Ask:** rerun the committed script, replace logs/16, or note the mismatch in the card. Test 7's "same environment as before" needs a real baseline read as root.

## Notes (no action needed)

- **ssh sessions pass the class guard.** They are class `user` too, so test 10's hand-run binary will get session id 28 and no seat. users.c still skips every session, because the seat is NULL. The expected result is right as written: no login1 seat proxy, no warning flood. With C1 it will also make no LightDM lookup.
- **Other session classes fail closed.** Only `user` is accepted, so systemd ≥256 classes such as `user-early` or `user-incomplete` are rejected and leave NULL. That is acceptable: logs/07 shows Unity sessions as `Class=user`.
- **Test 6.** For the "login1 seat proxy exists" evidence, a bpftrace uprobe on `login1_seat_proxy_new_for_bus`, or `G_MESSAGES_DEBUG` output of the planned `g_debug`, is more direct than inspecting match rules.
- **Test 11** now records the `systemctl restart lightdm` behind 6 → 31. That closes the round-1 evidence gap.

## Summary for the owner

Approved. Before or during coding:
- record C1 (gate the LightDM lookup on an accepted user-class logind session) and C2 (env pair rule) in DESIGN.md;
- fix the logs/16 environment read (C3) before test 7.

Code review should check, as DESIGN.md:111 already plans:
- the fail-closed invariant: no default seat, no path built from a name;
- the guards: class `user` and uid == `getuid()`;
- `data->cancellable` passed into each new async call.
