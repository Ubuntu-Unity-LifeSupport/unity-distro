# UNITY-20261201-007 + UNITY-20261201-006: a repeated end-session Open must not confirm; a cancelled request must not stay pending

Agent B, 2026-12-02. Round 1, for the Design Challenger. No code yet.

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
   - cinnamon-session's `cancel_end_session` (:1078-1110) and `close_end_session_dialog` (:4009-4045) never tell
     Unity: Close is sent only to Cinnamon or the Gtk dialog.
   - A later external request for the same action, from the session manager, is then confirmed at once.
   - Unity's Close handler (:450-453) does not reset `pending_action_` either.

## Design

### Unity (+unity17), `GnomeSessionManager.cpp` only

1. **Own versus external.** A new `bool pending_is_own_`:
   - set TRUE where `GnomeManager::Logout/Reboot/Shutdown` set `pending_action_`;
   - set FALSE where the Open handler sets `pending_action_` for an external request (:409);
   - cleared wherever `pending_action_` is set to NONE (`ConfirmLogout/Reboot/Shutdown`, `CancelAction`).
2. **A repeated Open never confirms an external request.** In the Open handler, when `pending_action_ == action`
   and `! pending_is_own_`:
   - this is a refresh, never a confirmation;
   - if `has_inibitors != inhibitors_shown_`, call `RequestDialog (action, has_inibitors)` so the dialog matches;
   - otherwise do nothing;
   - log "Refreshing the end-session dialog for action N".

   The confirm branch (:427-445) is taken only when `pending_is_own_`. The existing
   `pending_action_ == action && has_inibitors && ! inhibitors_shown_` branch (:418) stays for own requests.
3. **The user's click still works.** The click goes through `GnomeManager::Logout` etc.:
   - `EnsureCancelPendingAction` emits Canceled for the external request, so cinnamon-session cancels it;
   - `pending_action_` is set with `pending_is_own_ = TRUE`;
   - the session manager is called;
   - its Open then confirms, unchanged from today.
4. **Close clears the pending action** (UNITY-20261201-006). In the Close handler (:450-453), set `pending_action_ =
   NONE`, `pending_is_own_ = FALSE` and `inhibitors_shown_ = false`, without emitting Canceled: the session manager
   closed the dialog itself and needs no reply. The existing `cancel_requested` and `Closed` emissions stay.

### cinnamon-session: tell the shell when a request ends without its answer (the other half of -006)

5. In `cancel_end_session`, after the existing `close_end_session_dialog`, when the shell dialog proxy has an owner
   (Unity's `org.gnome.Shell` name), call its **Close** asynchronously and clear `shell_dialog_open`.
   - Unity then forgets an own request that the session manager cancelled (Unity point 4).
   - The call is async and fire-and-forget, so no shell can block the cancel.
   - gnome-shell's Close also just closes its dialog, so this is safe for a shell that implements the interface.
6. **No "single Open" guard in cinnamon-session.** A repeated Open is legitimate (fact 4), and refreshing the dialog
   on a late answer is useful. A guard would only hide Unity's defect, and would stop the inhibitor list from updating.

**Versions:**
- cinnamon-session point 5 is a small separate patch. It would be cinnamon-session **+unity10**, and part 2 of
  UNITY-20261017-003 moves to +unity11.
- Alternative: keep point 5 out and fix -006 in Unity alone. The DC is asked to weigh this (question 3).

### Overlap with part 2 (UNITY-20261017-003, 2B)

- 2B cancels a request in an inactive or locked session through `cancel_end_session`, which point 5 extends. With
  point 5, Unity also forgets that request: they fit together, with no conflict.
- 2B's `shell_dialog_open` exception (no second Open while a foreground dialog is up) becomes harmless instead of
  necessary once Unity refreshes rather than confirms. Part 2 can keep or drop it.

## Expected behaviour

| case | today | after |
|---|---|---|
| foreground: app inhibitor and a late client answer (logs/02) | logout with no click | the dialog stays; logout only on a click |
| switched-away return with an app inhibitor (UNITY-20261129-001 P3) | logout with no click | the dialog is shown on return; logout only on a click |
| foreground: the user clicks Log Out in Unity's dialog with an inhibitor | logout | logout (unchanged) |
| a Unity-initiated logout cancelled by the session manager, then a later external Logout(0) | auto-confirmed | dialog shown |
| non-interactive mode (`suppress-logout-restart-shutdown`), no inhibitors | proceeds | proceeds (unchanged, :392-398) |

## Tests (target2)

| # | test |
|---|---|
| T1 | logs/02's foreground case: no logout without a click; then a key press on the dialog's Log Out button (keyboard) logs out |
| T2 | P3, the switched-away return with an app inhibitor: on return, the dialog is up and the session waits; a click logs out |
| T3 | the indicator's own Log Out with an inhibitor (an own request): the dialog lists the inhibitor; confirm, and it logs out |
| T4 | -006: a Unity-initiated logout made to be cancelled (an XSMP client sending InteractDone(cancel=True)), then an external Logout(0): the dialog is shown, not auto-confirmed |
| T5 | regressions: a foreground logout with no inhibitors; the `suppress-logout-restart-shutdown` path; the unity unit tests (`tests/test_gnome_session_manager.cpp`, extended for repeated Open and Close) |

## Questions for the Challenger

1. Is `pending_is_own_` the right discriminator, or should Unity key on the Open's sender plus whether it called the
   session manager itself (a call in flight)?
2. Close silently clearing `pending_action_`: can a Close arrive between Unity's own request and its confirming Open,
   and drop a real confirmation?
3. cinnamon-session point 5 (Close on cancel): needed, or is Unity's side enough for -006? Any risk of calling Close
   on a shell dialog that is still opening (the synchronous Open)?
4. Anything in Unity's own UI paths (the lock screen, the indicator, keyboard shortcuts) that relies on a repeated Open
   confirming?
