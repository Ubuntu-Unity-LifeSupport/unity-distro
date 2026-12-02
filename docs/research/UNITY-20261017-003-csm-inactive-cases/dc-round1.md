# Design Challenger, round 1 (2026-11-29)

An ephemeral general-purpose subagent, read-only, with DESIGN.md, the logs and the patched +unity8 tree.

VERDICT: REVISE

Line numbers refer to the patched +unity8 tree under `.../scratchpad/cs-u8/cinnamon-session/`.

**Q1, the facts in DESIGN.md.** They check out, with two corrections:
- `request_reboot` (:3858), the cancel in `launch_gtk_dialog` (:4061-4064), `SaveYourselfDone(False)` reported as is_ok=TRUE (`csm-xsmp-client.c`:1253), InteractRequest reported as is_ok=FALSE (:1198) and `on_store_inhibitor_removed` not advancing the phase (:3494) are all as stated.
- **Wrong:** "NORMAL reaches the query phase after the user has confirmed" is false for Unity. `show_end_session_dialog` sets `shell_dialog_wanted=TRUE` and calls `request_logout(NORMAL)`, `request_reboot` or `request_shutdown` before anyone confirms (:4295-4305). The confirmation only comes later, from `open_shell_dialog` in `end_session_or_report_inhibitors` (:1343).
- **Wrong:** EA's "still sends them their SaveYourself" is not true for XSMP. compiz's query SaveYourself is still unanswered, so `do_save_yourself` only queues the END_SESSION one (`csm-xsmp-client.c`:419-423). Nothing goes on the wire until compiz answers the first one. D-Bus clients do get EndSession.

**Findings**

1. **Blocking: 1A can end the session without powering off.** After 1A, a background RequestShutdown/RequestReboot runs END_SESSION and EXIT. `csm_manager_quit` then calls logind `PowerOff(true)` or `Reboot(true)` (`csm-systemd.c`:528-535, 549-555). If logind or polkit refuses, `reboot_or_poweroff_done` emits shutdown-prepared(FALSE) and `on_shutdown_prepared` calls `csm_quit()` anyway (:473-482).
   - From an inactive session, polkit uses allow_inactive, the `*-multiple-sessions` actions and ignore-inhibit, and nobody can answer a challenge there. The user's apps are closed and the session is logged out, but the machine stays up. Today the session at least survives.
   - logs/02 kept the guest up with a root-held block inhibitor. With 1A, that same setup would test exactly this failure, not "reboots in about 32 s".
   - **Required:**
     - Measure `CanPowerOff`/`CanReboot` from the inactive session on target2, with only the greeter in front and with a second user's active session.
     - Decide what happens when the answer is not "yes", for example check it before END_SESSION and hold or cancel instead of closing apps.
     - Replace the block-inhibitor run with a real reboot/poweroff run.

2. **Blocking: 2A breaks when activation is only brief (light-locker).** logs/03 note: activating the session brought up light-locker's lock screen, and the session was `Active=no` again 15 s later.
   - On return, `notify::active` can go TRUE and then FALSE again. A handler that calls `open_shell_dialog` (a sync call, default 25 s timeout, :4256-4262) runs straight back into the compiz suspension.
   - The failure path is `launch_gtk_dialog`, whose cancel while in QUERY_END_SESSION (:4061-4064) is the very bug being fixed.
   - The design's line "the session becomes active behind the lock screen" also contradicts its own logs (`Active=no` until unlock).
   - **Required:**
     - On activation, defer (idle or a short delay) and check `active` again.
     - If Open fails while the request is held, or the session is inactive again, go back to holding. Never fall through to `launch_gtk_dialog`'s cancel.
     - Prefer an async Open.
     - Add a test: away request, then activate with light-locker on, then unlock.

3. **Blocking: SIGTERM and session removal are ignored while held.** SIGTERM leads to `csm_manager_logout(FORCE)` (main.c:116), which returns NotInRunning outside RUNNING (:3214-3219). On SessionRemoved, `active` keeps its last value and nothing is notified (`csm-systemd.c`:576-585).
   - So a held session ignores `systemctl poweroff` from the active user, or `loginctl terminate-session`, until systemd's SIGKILL timeout. Today that window is 26-56 s; 2A makes it unbounded.
   - **Required:** a held QUERY_END_SESSION must honour SIGTERM (set FORCE and call `end_phase`) and SessionRemoved (release the hold the same way). Add a test for each.

4. **Blocking: 2A's re-entry semantics are not stated.** After the grace, `query_clients` is NULL. So every late reply or client exit in QUERY_END_SESSION calls `query_end_session_complete` again (:3160-3162; disconnects arrive through :2453-2466).
   - **Required:** put the hold check inside `end_session_or_report_inhibitors`, after the `! shell_dialog_wanted && ! inhibited → end_phase` early return (:1314-1318), and only in the branch that would open a dialog (:1343).
   - With that placement:
     - a refusing client that later says OK, or an app whose inhibitor goes away, lets a no-prompt request proceed while the user is away. That matches the foreground behaviour; DESIGN.md should say so, which answers "should it then proceed: yes".
     - the Cinnamon/Gtk path, where a dialog is already shown, still just gets `emit_inhibitor_info_to_dialog`.
   - On activation, call `end_session_or_report_inhibitors`, not `open_shell_dialog` directly, so the inhibited check is run again.
   - Set `dialog_action` when holding, otherwise the dialog interface's Cancel is a no-op (:2741).
   - Clear the hold mark in `cancel_end_session`, `do_phase_query_end_session` and `end_phase`.

5. **Blocking: EA conflicts with 2A.**
   - (a) A dropped client that answers in QUERY during the hold, or that is responsive again after the user comes back and confirms, stays on the list. Its END_SESSION save is then not waited for. That contradicts the design's own claim that a client which answered is not affected.
     - **Required:** remove the id in `_handle_client_end_session_response` and on disconnect, and apply EA only if the session is still `! active` when `do_phase_end_session` starts (or clear the list on activation).
   - (b) If every client still to be waited for is on the list, `query_clients` stays NULL after the foreach in `do_phase_end_session` (:897-900). Nothing calls `end_phase` until the 30 s timeout.
     - **Required:** after the foreach, if `query_clients == NULL`, call `end_phase`, or part 2 if `next_query_clients` is set.
   - Keep ids rather than pointers (the design already says ids; client ids are never reused). Part 2 and `on_phase_timeout` are otherwise unaffected. A dropped client answering with do_last joins `next_query_clients` (:3169-3172), which is fine.

6. **Non-blocking: 1A's `!= FORCE` is acceptable** (answer to Q2). With `shell_dialog_wanted` set, the dialog is still requested after the grace (:1314, :1343), so no confirmation is skipped and the foreground is unchanged (`active` TRUE means no grace).
   - Fix the wrong fact in DESIGN.md.
   - Read `active` unconditionally, not only inside the grace `if`. The `|| ! active` skip (:1442) then does not depend on the mode check.
   - Make activation during the grace fire `_on_query_end_session_timeout` at once. Otherwise a user who returns waits up to 30 s with no dialog.
   - Name the types explicitly only if finding 1 is resolved by treating reboot and shutdown differently.

7. **Non-blocking: answer to Q3.** Sending to dropped clients is fine. For XSMP it is only queued (see the Q1 correction), and D-Bus clients can still save. Correct the wording.

8. **Non-blocking: missing cases to document or test.**
   - The dialog interface's Restart/Shutdown/Logout have no phase check (:2715-2733). A stale Gtk dialog can push a held request on into END_SESSION.
   - New clients are refused while held (RegisterClient, :1833).
   - `end_session_dialog_is_shown` ignores `shell_dialog_open` (:3944-3956), so a late reply in the foreground can call Open on Unity twice. Don't add a third caller.
   - Tests to add:
     - findings 1, 2 and 3;
     - an app inhibitor released while held;
     - a refusing client answering OK while held;
     - `xsmp-slow.c` answering after the grace while held (finding 5a);
     - every client on the EA list (finding 5b).

9. **Non-blocking: patch shape.** Neither upstream reads `active` in end-session logic, and gnome-session's stated direction is the opposite. For an upstream PR, split the work into separate patches (1A as a follow-up to the grace patch, 2A, EA) so 2A can be dropped or argued on its own.

**Q1 in DESIGN.md (2A or 2B):** 2A, with findings 2-4 fixed. 2B is simpler and can never strand a session, but it silently drops a request the user never learns about. If findings 2 and 3 cannot be closed cleanly, fall back to 2B, but only with a journal warning and no Gtk dialog left behind.
