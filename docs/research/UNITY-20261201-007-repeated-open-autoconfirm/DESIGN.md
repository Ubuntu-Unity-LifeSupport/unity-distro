# UNITY-20261201-007 + UNITY-20261201-006: a repeated end-session Open must not confirm; a cancelled request must not stay pending

Agent B, 2026-12-02. **Round 2**, for the Design Challenger. Round 1 was REVISE (dc-round1.md); the table at the end maps its findings. No code yet.

Line numbers refer to live sources:
- unity +unity15 (`ca2287d6`, `UnityCore/GnomeSessionManager.cpp`, `shutdown/SessionView.cpp`);
- cinnamon-session +unity9 (2e3bd31, patched tree).

Version order (C, 2026-12-02): A's K2 (UNITY-20261129-003) takes unity +unity16, so this change builds on K2's
published commit as **unity +unity17**.

## Facts

1. **Reproduced in the foreground** (logs/02; live stack, cinnamon-session +unity9, unity +unity15).
   - An app logout inhibitor is held, and Logout(1) opens Unity's dialog.
   - An XSMP client answers the query 5 s late. About 0.1 s after that answer the session ends, with no key sent and
     the inhibitor still registered.
   - Control (UNITY-20261017-003 logs/08): with the inhibitor alone, the dialog stays and the session waits.
2. **The switched-away return** of UNITY-20261129-001 P3 (logs/15 on +unity9, logs/23 on +unity8) is the same path:
   compiz's late answer, when the user comes back, is the late client.
3. **cinnamon-session sends Open again on every re-entry.**
   - `end_session_or_report_inhibitors` asks the shell when `shell_dialog_wanted || ! end_session_dialog_is_shown`.
   - `end_session_dialog_is_shown` (:4088-4100) ignores `shell_dialog_open`.
   - With `query_clients` empty after the query, every late answer or client exit calls `query_end_session_complete`
     again.
4. **A repeated Open is allowed by the de-facto protocol** (upstream-sweep.md).
   - gnome-session sends Open again on every inhibitor add or remove, to refresh the dialog
     (`gsm-shell.c` `on_need_end_session_dialog_update`; `gsm-manager.c` `on_store_inhibitor_removed`).
   - gnome-shell's `OpenAsync` rebuilds the dialog and confirms only on a click or when its timer runs out.
   - So a second Open from cinnamon-session is redundant but legitimate. **The defect is Unity's.**
5. **Unity's Open handler** (:359-447) uses `pending_action_` for two things:
   - **(a) Unity's own request.** The dialog's buttons (`SessionView.cpp`:231 and the others) call
     `GnomeManager::Logout/Reboot/Shutdown` (:828-904). These call `EnsureCancelPendingAction`, set `pending_action_`,
     then call the session manager. The session manager's Open for that action is the confirmation.
   - **(b) An external request.** A first Open with inhibitors sets `pending_action_ = action` and shows the dialog,
     with `inhibitors_shown_ = true`.

   A repeated Open for (b) falls into (a)'s confirm branch (:427-445). The stale-drop rule (:378-390) does not apply
   to the same action from the same sender. Our +unity15 commits (31bf416e, e2effde9, 5521ac19) do not cover this case.
6. **UNITY-20261201-006.** If an own request (a) is cancelled without an Open (for example, cinnamon-session refuses
   it, or the +unity9/part-2 path cancels it), `pending_action_` stays set.
   - cinnamon-session's `cancel_end_session` (:1134) and `close_end_session_dialog` (:4153) never tell
     Unity: Close is sent only to Cinnamon or the Gtk dialog.
   - A later external request for the same action, from the session manager, is then confirmed at once.
   - Unity's Close handler (:450-453) does not reset `pending_action_` either.

7. **cinnamon-session's `cancel_end_session` also runs for Unity's own Canceled signal** (`on_shell_dialog_signal`,
   :4341-4343). gnome-session sends Close only for a cancel that did not come from the shell (gsm-manager.c:2457-2460),
   never for the shell's Canceled (:2242-2246). (DC round 1, #1.)
8. **cinnamon-session ends a held NORMAL request with no click when its inhibitors go away.** A re-entry with nothing
   inhibiting takes the `end_phase` early return (:1380-1384). gnome-session keeps a NORMAL request waiting for the
   shell's answer (gsm-manager.c:633-638). (DC round 1, #4.)

## Design (round 2)

### Unity (+unity17), `GnomeSessionManager.cpp`

1. **Own versus external.** A new `bool pending_is_own_`, which says whether the pending action is Unity's own
   request (its Open is the confirmation) or an external request (its dialog waits for the user).

   | where | `pending_is_own_` |
   |---|---|
   | `GnomeManager::Logout/Reboot/Shutdown` (:828-904), where they set `pending_action_` | TRUE |
   | the non-interactive branch (:392-400): it is meant to proceed at once | TRUE (DC #3) |
   | the Open handler, setting `pending_action_` for an external request with inhibitors (:409) | FALSE |
   | the :418 branch (an own request found inhibited; the dialog shows them). The user's click re-requests through `GnomeManager::*`, which marks it own again, and its Open confirms, because `inhibitors_shown_` survives `Impl::CancelAction` | **FALSE** (DC #2) |
   | every place `pending_action_` becomes NONE (`ConfirmLogout/Reboot/Shutdown`, `CancelAction`, Close) | FALSE |

2. **A repeated Open never confirms an external request.** When `pending_action_ == action && ! pending_is_own_`,
   the Open is a refresh:
   - `RequestDialog (action, has_inibitors)` only if `has_inibitors != inhibitors_shown_`; otherwise nothing;
   - log "Refreshing the end-session dialog for action N";
   - never Confirm.

   The confirm branch (:427-445) needs `pending_is_own_`. As DC #9 notes, the refresh rarely fires: a repeated Open
   carries inhibitors, and `SessionController::Show` returns early for the same view (:93-95).
3. **The stale-drop rule** (:378-390). For an *external* stale pending, clear it without emitting Canceled, because
   cinnamon-session would apply that Canceled to the request whose Open is being handled. For an own stale pending,
   keep today's Canceled. (DC #7)
4. **Close** (:450-453; UNITY-20261201-006):
   - clear `pending_action_`, `pending_is_own_` and `inhibitors_shown_`, without emitting Canceled;
   - emit `cancel_requested`, which hides the dialog, only if an *external* request was pending, that is, a session
     manager dialog is up. A Unity-only RequestLogout dialog (SessionDBusManager.cpp:128-130) stays (DC #8);
   - `Closed` is emitted as today.

### cinnamon-session (+unity10)

5. **Close only for a cancel that did not come from the shell** (DC #1).
   - `cancel_end_session` gets a `from_shell` flag. Only `on_shell_dialog_signal`'s Canceled path passes TRUE.
   - When `! from_shell` and the shell proxy has an owner, cinnamon-session calls the shell's Close asynchronously,
     fire-and-forget.
   - In both cases `shell_dialog_open` is cleared.
   - This matches gnome-session. It closes -006 for the cancels Unity cannot otherwise see: an XSMP
     InteractDone(cancel), a D-Bus cancel, part 2's 2B.
   - A Close cannot land on a dialog that is still opening, because `open_shell_dialog` is synchronous (:4406)
     (DC round 1, answer to question 3).
6. **A held NORMAL request waits for the shell's answer** (DC #4).
   - In `end_session_or_report_inhibitors`: when `shell_dialog_open` is TRUE and `logout_mode` is NORMAL, a re-entry
     with nothing inhibiting does **not** call `end_phase`.
   - It calls `open_shell_dialog` again, so Unity's dialog drops its inhibitor list (a refresh), and waits for
     Confirmed*/Canceled. That is gnome-session's behaviour (gsm-manager.c:633-638).
   - NO_CONFIRMATION (Logout(1)) and FORCE are unchanged: with nothing inhibiting they go on, as gnome-session's do.
7. **No "single Open" guard.** A repeated Open is a legitimate refresh (fact 4).

**Versions** (C to confirm): cinnamon-session points 5-6 as **+unity10**, and part 2 of UNITY-20261017-003 moves to
+unity11. Unity points 1-4 as +unity17 on K2's +unity16.

### Remaining -006 gap (documented)

- An own pending can outlive a request that ends with neither an Open nor `cancel_end_session`, for example the
  forced-Gtk-dialog setting (`KEY_FORCE_GTK_END_SESSION`, which goes to `launch_gtk_dialog`).
- That setting is not used in Unity sessions (default false).
- A later external request for the same action would then be confirmed. Recorded, not fixed, here (DC #11).

### Races (documented; all benign, DC #6)

- A click during an in-flight repeated Open: the old request's Confirm is ignored by cinnamon-session (Canceled came
  first); the user sees one extra dialog.
- A cancel during an in-flight repeated Open leaves a dialog for an already-cancelled request. It never confirms, and
  a click starts a new request.

### Overlap with part 2 (UNITY-20261017-003)

There is no conflict (DC #12):
- 2B's unattended cancel is a non-shell cancel, so point 5 sends Close there, which is correct.
- 2B keeps its `shell_dialog_open` exception.

## Expected behaviour

| case | today | after |
|---|---|---|
| foreground: app inhibitor and a late client answer (logs/02) | logout with no click | the dialog stays; logout on Enter |
| switched-away return with an app inhibitor (UNITY-20261129-001 P3) | logout with no click | the dialog is up on return; logout on Enter |
| own request (indicator or `com.canonical.Unity.Session.Logout`) with an app inhibitor and a late client | logout with no click | no auto-confirm; logout on Enter |
| the user presses Log Out in Unity's dialog while an inhibitor is held | logout | logout, with one Enter and no loop |
| external Logout(0) with no inhibitors | dialog, then logout on a click | unchanged; the dialog stays |
| Logout(0) with only a slow client ("Not responding"), which then answers | logout with no click | the dialog waits for the click (point 6) |
| Logout(1) with an inhibitor that is released | logout | logout (unchanged, NO_CONFIRMATION) |
| an own request cancelled by an XSMP client, then an external Logout(0) | auto-confirmed | dialog shown |
| non-interactive mode, no inhibitors | proceeds | proceeds |

## Tests (target2, keyboard only)

| # | test |
|---|---|
| T1 | logs/02's case: no logout for 30 s; Enter on Log Out logs out |
| T2 | the switched-away return with an app inhibitor: the dialog is up on return and the session waits; Enter logs out |
| T3 | the indicator's own Log Out (power-off/logout action over D-Bus) with an inhibitor: the dialog lists it; Enter logs out |
| T4 | -006: first on +unity15 as the control (auto-confirm, and the XSMP cancel reaching `cancel_end_session` in the journal); then on the fix: an own request cancelled by `InteractDone(cancel=True)`, then an external Logout(0): the dialog is shown |
| T6 | external Logout(0), no inhibitors: the dialog stays at least 10 s; Enter logs out (DC #1a) |
| T7 | app inhibitor: a single Enter on Log Out logs out, with no loop (DC #1b) |
| T8 | an own logout via `com.canonical.Unity.Session.Logout` with an app inhibitor and a late client: no auto-confirm (DC #2) |
| T9 | Logout(0) with only a slow client: the dialog waits (point 6) |
| T5 | regressions: a foreground Logout(1) with no inhibitors; non-interactive mode (`suppress-logout-restart-shutdown`); UNITY-20261129-001's P1 and P7 |

**Unity unit tests** (`tests/test_gnome_session_manager.cpp`):
- a repeated external Open does not confirm;
- :418 followed by a repeated Open does not confirm;
- Close clears an own pending;
- non-interactive mode still confirms;
- a stale external pending is dropped without Canceled;
- the existing SeenInhibitorsAreConfirmed, InhibitorsSeenThenCancelledAreShownAgain and ImmediateLogout still pass.

## Questions for the Challenger (round 2)

1. Point 6: is "shell_dialog_open + NORMAL → wait" safe with Unity's own requests? Which logout_mode does Unity's
   `GnomeManager::Logout` ask for, and does its confirming Open always clear `shell_dialog_open` before a re-entry?
2. Point 3: is clearing an external stale pending without Canceled right in every case?
3. Anything else blocking?

## Round-1 findings and where they are answered

| # | answer |
|---|---|
| 1 | point 5: Close only for a non-shell cancel (`from_shell`); T6, T7 |
| 2 | point 1: :418 sets `pending_is_own_ = FALSE`; T8 |
| 3 | point 1: the non-interactive branch sets it TRUE; unit test |
| 4 | point 6 (NORMAL waits); T9 |
| 5 | answered in point 5 (a Close between request and Open only for a real non-shell cancel) |
| 6 | the Races section |
| 7 | point 3 |
| 8 | point 4 |
| 9 | noted in point 2 |
| 10 | line numbers corrected (fact 6; patched-tree numbers throughout) |
| 11 | the Remaining -006 gap section |
| 12 | the Overlap section |
