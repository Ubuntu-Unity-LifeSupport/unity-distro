# Verifier: unity +unity17 at e23e3905 (source and unit tests only), 2026-12-12

Verdict: **PASS**. No blocking findings. Independent subagent; summary of its report. Nothing was tested live.

Checked by running (native builds under dbus-run-session, not the package build):
- **One IsSessionManager call per Open, only where needed** (GnomeSessionManager.cpp:380-382). On instrumented code
  the call counts in six cases were 0, 1, 0, 1, 1, 1, matching the card's table and two more cases. With an own request
  pending and another action requested there is still no call, as on f4a51334.
- **A failed or timed-out IsSessionManager** returns false, so Canceled is sent, never a confirmation; this is
  +unity16's behaviour. Shown with a mutant whose name lookup fails: "Canceled ConfirmedReboot Closed" in
  non-interactive mode.
- **The tests catch their defects:** the f4a51334 stale-drop rule, a session-manager check that is always true, Close
  that always requests a cancel, and a check only for the same action are each caught by the tests meant for them.
- **The previous INCOMPLETE is closed:** CloseHidesOwnInhibitedDialog and StaleOwnInhibitedPendingIsDroppedSilently
  exist, fail on 62adc60a and pass on e23e3905.
- **Whole diff 62adc60a..e23e3905:** no path confirms an external request without the user, and nothing leaves the user
  unable to log out.
- **Trees and results:** the package branch equals the tested tree except for the fixture and the debian/rules harness.
  64/64 on e23e3905, 56/8 on 62adc60a and 62/2 on f4a51334 match the raw logs and the Verifier's own runs.
- **The changelog** parses, the version follows +unity16, and the date is UTC.

Non-blocking notes (backlog candidates, not part of UNITY-20261201-007):
1. A Close without the "something pending" check survives the suite. A test with an external dialog that the user
   cancels, followed by Close, would catch it. TearDown does not reset `pending_kind_`.
2. The non-interactive replaced-request test uses the same action (REBOOT), not another action.
3. Changelog wording: Close does not check its sender, and the new silent drop when the session manager replaces its own
   request is not mentioned.
4. In non-interactive mode, an external request whose inhibitors go away now waits for a click (DESIGN R3-2).
