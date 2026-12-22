# UNITY-20261220-002: Design Challenger, round 4 (DESIGN.md revision 4)

APPROVE

Revision 4 meets round 3's conditions 1–3. With them in place, the combined design keeps every coordinator constraint, and I found no new path that fails open.

**Round 3 conditions**
1. **Met.** Revision 4 item 1 reads `Session(id).Display`, compares it with `$DISPLAY` within the same 1 s deadline, and treats a mismatch, an empty value or a failed read as "unknown". That means an empty stamp and row 5. It has a gtest case, and target test 1 must check the logged row. Logind does fill Display for the LightDM sessions: logs/03–06 show `Display=:0` for sessions 3, 16, 25, 54 and 70. Logind also leaves stopping sessions out of `User.Display`, so the id cannot be the closing old session.
2. **Met.** `AutomaticLogin()` is called once at startup, and that one value picks the path and decides row 1. A stamp in `~/.cache` therefore never reaches row 7.
3. **Met.** Item 2's text is corrected in place.

**Coordinator constraints**
- **Same-session re-lock:** rows 6 and 1 are unchanged, and test 2 covers SIGSEGV, SIGKILL and a recorded unity7.service restart.
- **Autologin (LP #1600389):** unchanged.
- **Measured case R1–R3:** fixed. The stamped session is gone, the new session's Display is `:0`, and its LockedHint is "no" at start, which gives row 7.
- **Version:** +unity25 after +unity24 is fine.

**`$DISPLAY` forms**
An exact string compare can only fail closed. `":0.0"` or `"localhost:10.0"` against logind's `":0"` is a mismatch, which means "unknown" and then a prompt. The cost is that the fix quietly turns into "always prompt" for that setup, and test 1 catches that. A compare that matches when it should not would need another session with the same X display, and only the ended session can have one.

**Existing behaviour, not a regression**
`AutomaticLogin()` returns false on an AccountsService error (GnomeSessionManager.cpp 756–790). The design cannot tell an error from a real false without widening the API. Today's code behaves the same way, so this is not new.

**Implementation conditions**
1. Call `AutomaticLogin()` before the 1 s deadline and outside it, since it has its own 2×500 ms timeouts. Do not let it use up the budget that row 7 needs.
2. Name one source for Unity's display, either `g_getenv("DISPLAY")` or the X connection's display string, and use it everywhere. An empty value means "unknown". Use an exact compare. If anything is normalised, strip only a trailing `.N` screen suffix, from both sides. Log both raw strings on the INFO line.
3. Read `Display` on the object path that `GetSession` returns, not on a path built by hand.
4. Target test 1 passes only if it logs row 7 with both Display strings. Row 3 or row 5 there means not fixed, not a pass.
5. Record one residual risk in the README. GnomeSessionManager chooses its LockedHint session with its own lookup, by the same rule. They could diverge only through a race at startup when a second display session appears.

**Clarity:** read in order (revision 2 body, then revision 3, then revision 4, later sections winning), the document can be implemented without ambiguity once condition 1 settles the deadline.
