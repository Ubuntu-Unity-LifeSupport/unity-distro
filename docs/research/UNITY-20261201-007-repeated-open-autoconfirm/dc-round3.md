# Design Challenger, round 3 (2026-12-02)

An ephemeral general-purpose subagent, read-only.

VERDICT: APPROVE

The Round 3 logic closes all of round 2's findings and adds no new blocking defect in Unity or cinnamon-session. The code can be written as stated. However, the T10–T12 key sequences rest on a wrong fact and must be corrected before target testing (condition 1), and two points still assume two kinds where there are now three (conditions 2 and 3).

**Findings**

1. **Non-blocking, but a factual error in the design. The T10 and T12 keys are wrong.**
   - R3-7 says "the SHUTDOWN mode that a reboot or shutdown request opens focuses Shut Down". That is not what the code does.
   - SessionController.cpp:44-50: `reboot_requested` opens SHUTDOWN mode, but `shutdown_requested` opens FULL mode.
   - SessionView.cpp:262-270: only SHUTDOWN mode focuses Shut Down. FULL mode focuses the view itself, so Enter does nothing.
   - **T10:** the indicator's power-off action (`RequestShutdown`, SessionDBusManager.cpp:144-146) opens FULL mode. **T12:** an Open of type 1 also opens FULL mode.
   - Run as written, both would show "no poweroff", which looks like a regression.
   - Required:
     - T10 and T12 press **Right, then Enter**. With focus on the view, Right picks the last button, which is Shut Down (SessionView.cpp:343-354).
     - Correct the sentence in R3-7.
     - T12 must say that the request goes to cinnamon-session's `org.gnome.SessionManager.Shutdown` over gdbus. Unity's own `com.canonical.Unity.Session.RequestShutdown` never reaches the session manager, so it is not an external request.

2. **Non-blocking. T11 tests nothing.**
   - Escape before any button is activated never sends a Reboot, so no request reaches cinnamon-session at all.
   - Required replacement:
     1. Hold an app inhibitor and start a late XSMP client.
     2. Call `RequestReboot`; SHUTDOWN mode opens with Shut Down focused.
     3. Press Left to reach Restart (Right also reaches it, because KeyNavIteration wraps, :363-370), then Enter.
     4. The own Reboot's Open lists the inhibitor and takes the :418 path. `inhibitors_shown_` is set only in `Impl::RequestDialog`, not by the SessionDBusManager path, so the dialog comes back, now OWN_INHIBITED.
     5. When the late client answers, the dialog only refreshes and there is no reboot. This checks the new row "own Restart whose Open carries an app inhibitor, then a late client answer: waits".
     6. Escape: the request is cancelled and the session keeps running.

3. **Non-blocking. Point 4 (Close) ignores OWN_INHIBITED.**
   - The :418 dialog is a session-manager dialog that is on screen. When a client cancels the request, Close should hide it, as it does for EXTERNAL.
   - Required:
     - Emit `cancel_requested` when `pending_action_ != NONE && kind ∈ {EXTERNAL, OWN_INHIBITED}`.
     - Test the kind before clearing, and never act on a kind left over from an earlier request.
     - Add a unit test: Close with an OWN_INHIBITED pending emits `cancel_requested` and no Canceled.

4. **Non-blocking. Point 3 (the stale-drop rule) does not classify OWN_INHIBITED.**
   - OWN_INHIBITED has already had its Open, so cinnamon-session is waiting on that dialog, just as for EXTERNAL.
   - A Canceled emitted inside the new Open's handler would land on the request being opened, because `shell_dialog_open` is set before the synchronous call (csm-manager.c:4404).
   - Required: drop an OWN_INHIBITED stale pending silently, like EXTERNAL. Only OWN keeps today's Canceled. Add a unit test.

5. **Non-blocking. The OWN row of the matrix is too loose.**
   - The OWN row with inhibitors must keep :418's `!inhibitors_shown_` guard (GSM-u15.cpp:418).
   - With `inhibitors_shown_` TRUE it confirms. That is the T7 click-through path: `Impl::CancelAction` does not reset the flag, only the public `CancelAction` (:984) does.
   - Write this into the matrix so nobody turns OWN plus inhibitors into an unconditional switch to OWN_INHIBITED.

6. **The question you asked: can OWN_INHIBITED plus an Open with no inhibitors confirm something the user did not confirm? No.**
   - **Own Logout(1)** is NO_CONFIRMATION. When its inhibitors go away, cinnamon-session takes `end_phase` itself, and point 6 excludes it, so Unity never sees that Open.
   - **Reboot/Shutdown (NORMAL):** OWN_INHIBITED exists only after `RequestDialog(action, true)`, so the inhibitors were shown.
     - An empty Open means `csm_manager_is_logout_inhibited` is FALSE (csm-manager.c:4396-4398): nothing is left to show.
     - :418's purpose ("show them before going ahead") applies only while inhibitors are present.
     - The user did ask for this action, and the behaviour equals today's.
   - **Open from another sender:** the stale-drop runs first, so it cannot confirm.
   - **Locking or dismissing the dialog** goes through Cancel, so no unattended OWN_INHIBITED pending survives.
   - One limitation stays as today: `inhibitors_shown_` is a single flag, not a set of inhibitors. A user who saw only "Not responding" and then clicks can confirm past an app inhibitor that appears later. Record it next to the -006 gap; it is out of scope.

7. **R3-3 and R3-4 check out against the patched tree.**
   - `shell_dialog_wanted` is otherwise cleared only at :1414 and :3299. Clearing it after `cancel_end_session`'s early returns is correct.
   - After the :1380 fall-through, the code reaches :1409 (`!end_session_dialog_is_shown`), then `open_shell_dialog`, and returns before `emit_inhibitor_info_to_dialog`. Correct.
   - It does not fire under terminate (:3299-3300).

8. **Non-blocking. The "must pass" list in R3-6 is incomplete.**
   - Also name `PendingActionIsNotConfirmedByOtherCallers`, `UnseenInhibitorsAreShownBeforeConfirming`, `ImmediateShutdown` and `ImmediateReboot` (test file :964, :1050, :1093, :1224).
   - I traced the logic: all of them, and `StalePendingActionDoesNotBlockRequests`, pass under R3-1.

**Implementation conditions**

1. Correct T10–T12 in DESIGN.md before target testing (findings 1–2): Right then Enter in FULL mode, T12 sent through cinnamon-session's `Shutdown`, and T11 replaced.
2. Close hides the dialog for EXTERNAL and OWN_INHIBITED, and only while an action is pending (finding 3).
3. The stale-drop is silent for EXTERNAL and OWN_INHIBITED, and keeps Canceled for OWN (finding 4).
4. State the `!inhibitors_shown_` guard explicitly in the OWN row (finding 5).
5. Unit tests: the R3-6 list, plus Close with OWN_INHIBITED, a stale OWN_INHIBITED, and an OWN pending with inhibitors when `inhibitors_shown_` is TRUE (confirms).
6. Every assignment of a non-NONE `pending_action_` also sets `pending_kind_`, including the non-interactive branch.
7. Redo the line references after rebasing onto K2 (R3-8). Recheck SessionController.cpp:44-50 there, because findings 1 and 2 depend on it.
