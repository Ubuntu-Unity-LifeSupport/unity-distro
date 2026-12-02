# Design Challenger, round 2 (2026-12-02)

An ephemeral general-purpose subagent, read-only.

VERDICT: REVISE

The design gets most things right, but there is one blocking gap. Point 6 also applies to Unity's own Restart and Shut Down requests. When a client is slow to answer, the user would have to confirm a second time, and the design neither mentions nor tests this.

**Blocking**

1. **Point 6 together with the :418 branch asks again for a Restart or Shut Down the user already confirmed.**
   - **Facts:**
     - `GnomeManager::Logout` sends `Logout(1)`, which is NO_CONFIRMATION (GSM-u15.cpp:825-830). Point 6 never applies to it.
     - `GnomeManager::Reboot/Shutdown` send `Reboot`/`Shutdown` with no arguments (GSM-u15.cpp:870-871, :896-897).
     - In cinnamon-session those calls go to `csm_manager_reboot`/`csm_manager_shutdown` → `show_shutdown_dialog`, which sets `logout_mode = NORMAL` (csm-manager.c:4479-4481). Since Cinnamon isn't running, `show_end_session_dialog` then sets `shell_dialog_wanted = TRUE` (:4447).
     - The dialog interface's `RequestReboot`/`Restart` are not what Unity calls.
   - **The sequence:**
     1. The user presses Restart in Unity's dialog. That dialog listed no inhibitors.
     2. A client takes longer than 1 s to answer the query, so cinnamon-session adds a "Not responding" inhibitor (:1559-1579).
     3. The Open carries that inhibitor. Unity takes the :418 branch, so the request becomes external.
     4. The client answers. Because the mode is NORMAL and `shell_dialog_open` is TRUE, point 6 sends Open again with no inhibitors.
     5. Unity treats that as a refresh: the dialog redraws with no inhibitors and waits.
   - **Effect:** today the machine restarts there (`end_phase`). After the change it needs a second Enter even though nothing is inhibiting. Logout from the same dialog (`Logout(1)`) still goes ahead without one, so the three buttons behave differently.
   - **gnome-session is not a full precedent.** It only waits because gnome-shell's dialog then counts down `timeout_length` (60 s here) and confirms by itself. Unity ignores that timeout.
   - **Required, one of:**
     - **(a)** Give the :418 branch its own state, for example `pending_kind_ ∈ {OWN, OWN_INHIBITED, EXTERNAL}`. A repeated Open for OWN_INHIBITED with no inhibitors confirms. One that still carries inhibitors only refreshes, so round-1 #2 stays fixed.
     - **(b)** Accept the second confirmation explicitly: add a row to Expected behaviour and a test.
   - Either way, add a unit test and a target test for an own Shut Down plus a client slower than 1 s (see the tests note under finding 2).

2. **Not one T test covers the Reboot/Shutdown path (NORMAL plus `shell_dialog_wanted`). Point 6 changes it and point 1 relies on it.**
   - **Required:** add at least a Shut Down variant of T1/T7, plus the case in #1.
   - Restarting from inside the guest is not allowed on target, so:
     - A Reboot test runs up to the dialog and then Escape (cancel).
     - Only Shut Down actually ends the session. Then do the cold cycle: wait for `safe_to_snapshot`, then `start_vm`.
   - **Keyboard facts (SessionView.cpp):**
     - LOGOUT mode focuses Log Out.
     - The dialog that a reboot request opens (SHUTDOWN mode) focuses **Shut Down**, not Restart.
     - FULL mode focuses no button, so it needs arrow keys.
   - Write out the exact key sequences.

**Non-blocking / implementation conditions**

3. **Point 5 placement.** Send the Close only after `cancel_end_session`'s early returns: `phase < QUERY_END_SESSION` and `terminating` (csm-manager.c:1137-1144). Put it next to `close_end_session_dialog` (:1154).
   - **Callers I classified:**
     - :4342, the shell's Canceled → `from_shell` TRUE.
     - :3194, an XSMP or D-Bus client cancel → FALSE, Close is correct.
     - :2817, the dialog interface's Cancel from the Cinnamon or Gtk dialog → FALSE. Unity only holds a pending action there after a timed-out Open, and Close is right then.
     - :4213, `launch_gtk_dialog`'s recovery → FALSE. It can be reached after `open_shell_dialog` fails in QUERY. Close then cleans up an Open that Unity handled late; with no owner, nothing is sent.
     - Part 2's 2B → FALSE.
     - There are no other callers.
   - The Close must not depend on `shell_dialog_open`. -006's own `Logout(1)` has `shell_dialog_open` FALSE.
   - **Can a Close hide a dialog the user is looking at?** I found no case where that is wrong:
     - Unity's own Canceled no longer causes a Close.
     - External Logout(0) with no inhibitors leaves cinnamon-session in RUNNING after Unity's Canceled, so no Close follows.
     - A real client cancel hides an external dialog for a request that is gone, which is correct (gnome-session does the same).
     - A Unity-only RequestLogout dialog is protected by point 4.

4. **Point 5 should also clear `shell_dialog_wanted` in `cancel_end_session`.** Example: an own Reboot is cancelled by XSMP before its Open, and `wanted` stays TRUE. A later external `Logout(1)` then gets an Open, and Unity shows a dialog for a no-confirmation logout. This bug exists today; it is cheap to fix here.

5. **Point 6 code shape.**
   - Inside the :1380 early return, use: `if (shell_dialog_open && logout_mode == NORMAL)` fall through to the Open, else `end_phase`.
   - Make sure it reaches `open_shell_dialog` (in Unity, `!end_session_dialog_is_shown` is TRUE) and sends an empty inhibitor list (`open_shell_dialog` :4396-4398 already does that).
   - It does not fire under the terminate latch: `csm_manager_terminate` clears `shell_dialog_open` and sets FORCE (:3299-3310).
   - **Does the confirming Open's signal always clear `shell_dialog_open`?** Yes:
     - Unity emits Confirmed* inside its Open handler, before the reply.
     - cinnamon-session handles the signal right after its synchronous Open call returns. The handler clears the flag, and `do_inhibit_dialog_action` sets FORCE (:1350).
     - Only a client answer queued just before the signal is dispatched can re-enter first. Then the extra Open brings up a dialog briefly, and the Confirmed* still wins because it is queued first. This is benign. Add it to the Races section.

6. **Point 2 ordering.**
   - The refresh branch (`pending == action && !own`) must come before both the :418 branch and the confirm branch.
   - Point 6 brings the refresh path back to life. DC #9's "dead code" no longer holds: an Open with no inhibitors after one with inhibitors now really calls `Show` again (SessionController.cpp:91-114). I found no path where it re-shows a view the user dismissed, because every button, Escape, a click outside and locking go through Cancel or an own request first.
   - In non-interactive mode, an external request whose inhibitors go away now waits for a click (today it ends). State this in Expected behaviour, or confirm it under (a).

7. **Point 1 table.**
   - The error callbacks also set `pending_action_ = NONE` (GSM-u15.cpp:836, :878, :904). So do public `GnomeManager::CancelAction` (:981-986) and `EnsureCancelPendingAction` (via `CancelAction`).
   - That is harmless as long as the invariant is "every assignment of a non-NONE action also assigns `pending_is_own_`". Write that invariant down rather than a list of places that clear it.
   - Suspend, Hibernate and Lock cancel through Canceled (from the shell, so no Close), which is fine. SwitchToGreeter leaves the pending action as it is, as today.

8. **Point 3** is acceptable. The stale-drop runs during the session manager's Open, so a Canceled there would cancel the request being opened.
   - One edge case: an Open from a sender other than the session manager, with inhibitors, while cinnamon-session still holds an external request. The silent drop leaves cinnamon-session in QUERY, and a later repeated Open from point 6 makes the dialog switch back and forth.
   - This is exotic and ends with the user's next click or Cancel. Document it.
   - Keeping Canceled for an own stale pending is right.

9. **Point 4 breaks the existing `CancelRequested` unit test** (test_gnome_session_manager.cpp:1275-1290). That test sends Close with nothing pending and expects `cancel_requested`.
   - **Required:** rewrite it with an external pending action first.
   - **Add unit tests:**
     - Close with nothing pending or an own pending does not emit `cancel_requested`.
     - Close never emits Canceled.
     - A refresh whose inhibitors changed calls `RequestDialog`.
     - A refresh with the same inhibitors emits nothing.
   - `StalePendingActionDoesNotBlockRequests`, `SeenInhibitorsAreConfirmed` and `InhibitorsSeenThenCancelledAreShownAgain` pass under the design as written; I traced each one.

10. **T4 and T6 depend on `logout-prompt=true`** (the schema default). Otherwise Logout(0) never sends Open, and the control and the fix look the same. Check it in setup.

11. **Rebase onto K2.** Once Unity is rebased onto K2 (+unity16), redo the line references. Check whether K2 touches GnomeSessionManager.cpp or SessionController.cpp.

All the line references in round 2 match the live trees: GSM-u15 :359-453 and :828-904; csm-manager :1134, :1380, :4088, :4153, :4341, :4406. Round-1 findings #3, #5, #7, #8, #10, #11 and #12 are closed correctly. #1 and #2 are closed, subject to #3 and #9 above. #4 is closed in substance, but it opens finding 1 above.
