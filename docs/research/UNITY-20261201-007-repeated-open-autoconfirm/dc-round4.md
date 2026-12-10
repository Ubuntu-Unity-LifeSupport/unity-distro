# Design Challenger round 4: the stale-drop rule and another caller (2026-12-10)

Verdict: **APPROVE**, no blocking findings. Independent subagent; summary of its report.

Reviewed delta on f4a51334: an EXTERNAL or OWN_INHIBITED pending is dropped silently only if the caller is the session
manager. For any other caller Unity emits Canceled, as +unity16 does. With it, the two missing condition-5 tests and one
test for the change.

1. The claim holds. External inhibited reboot pending, non-interactive mode, another client's Open without inhibitors:

   | other client's Open | f4a51334 | +unity16 and the delta |
   |---|---|---|
   | Logout | ConfirmedLogout, Closed | Canceled, ConfirmedLogout, Closed |
   | Reboot | ConfirmedReboot, Closed | Canceled, ConfirmedReboot, Closed |

   In cinnamon-session +unity10 (read, not run) a Confirmed alone forces the end past the inhibitor. After Canceled, the
   Confirmed is ignored. An interactive case exists too: with inhibitors in the other client's Open, f4a51334 sends no
   Canceled and cinnamon-session stays in QUERY.
2. Recommended: ask IsSessionManager once. The delta calls it twice for the same action (500 ms timeout each), and the
   two answers can differ.
3. DESIGN.md condition 3 and the second R3-5 bullet must follow the code.
4. The session indicator's own Open while a request is pending cancels that request in all three versions.
5. If IsSessionManager fails, a genuine repeated Open is treated as another caller's: the request is cancelled, never
   confirmed. This is +unity16's behaviour.
6. An Open racing with a session manager restart can at worst cancel a request, not confirm it.
7. Test gaps: no test for the non-interactive case, and none for "Close with nothing pending emits no cancel_requested"
   (R3-6).

Run natively (gtest 1.17, the fixture change): the delta passes; f4a51334 fails only
ExternalPendingReplacedByOtherCallerIsCanceled; 62adc60a fails 7, including both condition-5 tests. Four mutants of the
Close and stale-drop code are each caught by the test that should catch them; a Close without the "pending" check is not
(finding 7). Nothing was tested live.
