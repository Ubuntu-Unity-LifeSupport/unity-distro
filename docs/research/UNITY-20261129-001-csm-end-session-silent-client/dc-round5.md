# Design Challenger, round 5: part 1 (2026-12-01)

An ephemeral general-purpose subagent, read-only, with this card's DESIGN.md (round 5), dc-round4.md and the patched +unity8 tree.

VERDICT: APPROVE

Approval comes with binding conditions, listed at the end. The code design is sound: I found no remaining path back to RUNNING, no path to a reboot or shutdown `logout_type`, and no reachable assert. One round-4 finding (#2) is only half closed, and several tests could pass without proving anything. Both need fixing in DESIGN.md before code, but neither changes the structure. Line numbers are from the patched +unity8 tree.

**Round-4 findings, checked against the code**

- **Closed correctly:** #1, #3, #4, #5, #6, #7, #8, #10, #11, #12, and #13 for P6.
  - #1: skipping the lockdown check at :565-569 when terminating lets RUNNING go to QUERY. `request_logout` itself has no lockdown check (:3910-3918).
  - #8: once the latch check comes first, the assert at :1288 cannot be reached.
- **Partly closed:** #2 (finding 1), #9 (finding 4), #13 for P7 and P8 (finding 2).

**Findings**

1. **Non-blocking (condition C1). Round-4 #2 is still open for RUNNING.**
   - With FORCE, `_on_query_end_session_timeout` never reads `active` and records nothing (:1415-1417, :1442-1444). After a RUNNING terminate in a switched-away session, END_SESSION therefore waits the full 30 s for a silent compiz: about 31 s in total.
   - The impact is small. `terminate-session` also kills X, so compiz disconnects and END_SESSION moves on (:2964-2969, and `_disconnect_client`'s END_SESSION branch). The wait only shows when X survives, for example SIGTERM to the main process alone while switched away.
   - Round 4 required either a fix or a stated timing. DESIGN says neither.
   - **Required:** either add each id to `silent_clients` in that loop when `terminating && !active` (read `active` while terminating), or state the ~31 s and add a test for SIGTERM to main in RUNNING while switched away.

2. **Non-blocking, but tests P7, P8 and P9 can pass without proving anything (C2).**
   - In the foreground, every client answers fast. After the SIGTERM, cinnamon-session reaches EXIT and exits in about 1-2 s (:956-963, :501-502).
   - The dialog methods in P7, `InteractDone(cancel)` in P8 and the second event in P9 would then reach a process that is already gone. The session ends whether or not the latch works.
   - **Required:** keep END_SESSION open with a client that answers late, for example `xsmp-slow` delaying its END_SESSION answer by about 20 s. For P9, the client must not use X, so that it survives `terminate-session`. Before each step, check that `org.gnome.SessionManager` is still owned and that `IsSessionRunning` is false. Afterwards, check the journal shows no "Cancelling the end of session" line.

3. **Non-blocking: P11's premise is unproven (C3).**
   - b003.sh's own description of reboot mode (lines 11-12) is that the root block inhibitor makes the reboot "stop at logind's refusal". In logs/02 the request never reached logind (README:41), so "as in logs/02" gives no evidence that the call waits.
   - `Reboot(interactive=TRUE)` blocked by an inhibitor waits only if a polkit agent shows a prompt for `reboot-ignore-inhibit`. Otherwise logind fails the call: `reboot_or_poweroff_done` → `shutdown-prepared(FALSE)` → `csm_quit` (csm-systemd.c:500-513, csm-manager.c:473-484). cinnamon-session then exits before `terminate-session` runs, and P11 passes without testing anything.
   - **Required:** before `terminate-session`, confirm that cinnamon-session is alive, that "Attempting to restart using systemd" is logged with no "Unable to shutdown/restart" line, and that the polkit prompt is on screen (screenshot). If that state cannot be reached, record the EXIT row as untested.
   - "The guest does not reboot" depends on logind and polkit, not on cinnamon-session. Say so.

4. **Non-blocking: how the EXIT row knows a logind request is pending (C4).**
   - The design does not say. `on_shutdown_prepared` disconnects itself (:477), and `quit_requested` stays TRUE either way.
   - Simplest: in EXIT, call `csm_quit()` unconditionally. It is idempotent: in EXIT the LOGOUT type has already called it (:501-502), and the reboot/shutdown types' only pending work is `on_shutdown_prepared`, which just calls `csm_quit`.
   - Otherwise use `g_signal_handler_find (system, G_SIGNAL_MATCH_FUNC|G_SIGNAL_MATCH_DATA, …, on_shutdown_prepared, manager) != 0`.
   - State that a request logind has already accepted (waiting for PrepareForShutdown) still reboots. That is correct, but "never becomes a poweroff or reboot" only covers requests not yet sent.

5. **Non-blocking: the "never reboots" claim should be limited to cinnamon-session's own calls.**
   - `close_end_session_dialog` (:4009-4044) never closes Unity's dialog, so after a QUERY terminate it stays on screen.
   - While cinnamon-session is alive, clicking it is safe: Unity calls `Reboot`, gets NotInRunning, and `SessionManagerRefused` stops it (unity GnomeSessionManager.cpp:86-91, 805-829).
   - After cinnamon-session exits, Unity's call gets ServiceUnknown, which is not a refusal, so Unity falls back to logind Reboot/PowerOff itself.
   - Recommend an async `Close` to the shell dialog on terminate when `shell_dialog_open` is set. At minimum, reword the claim.

6. **Non-blocking: implementation conditions (C5).**
   - `csm_system_is_active ()` does not exist. Read the `active` property with `g_object_get` as the grace does (:1417).
   - `do_phase_end_session_part_2` (:905-930) shares `_client_end_session`. Initialise the new fields of `ClientEndSessionData` there, since it is a stack struct filled field by field.
   - Latch the methods listed at :2706-2744 plus IgnoreInhibitors. Do not latch GetCapabilities (:2755).
   - Before RUNNING, set phase EXIT before `csm_quit()`, as `on_name_lost` does (main.c:85-94), so a queued handler does not restart apps.

7. **Non-blocking: the reason given for keeping the silent list is slightly off.**
   - A user who comes back and confirms is active, so the skip never applies to them.
   - What the list really does in a held QUERY is make a terminate after the drop skip compiz, which has left `query_clients` by then. Removing the id when compiz answers then restores the wait.
   - Correct the text. As written, P3 cannot exercise the removal on answer.

8. **Non-blocking, existing bug, worth a board ticket; it muddies P3.**
   - In a held QUERY, a late answer or disconnect re-enters `query_end_session_complete` (:3160-3163, and the QUERY branch of `_disconnect_client`). That calls a second `open_shell_dialog`.
   - Unity accepts a repeated Open of the pending action as confirmation and confirms without a click (GnomeSessionManager.cpp:365-381).
   - In P3, compiz's late answer arrives right after the user comes back, so the logout may be confirmed automatically, not by the user. P3 must record which happened.
   - The same path can bypass inhibitors in the foreground. Part 1 does not introduce it.

9. **Non-blocking: SessionRemoved now ends the desktop, so the session choice matters more.**
   - Our session is chosen from the own process, then `XDG_SESSION_ID`, then `User.Display` (csm-systemd.c:403-416). A wrong choice used to cost a log line; now it ends the desktop.
   - Log the source at warning level, and check it in P6.

**Answers to the questions**

1. **Is the latch complete?** Yes, inside cinnamon-session.
   - Every path that sets a reboot/shutdown `logout_type` or reaches `end_phase` from outside is latched or refused once the phase has left RUNNING: :3867, :3878, :4195-4201, :2716-2733, :1285, :3116, :4065, :4190.
   - With #1 fixed, RUNNING is always left.
   - The remaining gap is Unity's own fallback after cinnamon-session exits (finding 5).
2. **EXIT with a pending logind request: `csm_quit()` on terminate?** Agreed. Make it unconditional (finding 4).
3. **Is patch A's trade-off acceptable?** Yes.
   - It applies only to ids the grace has already dropped, or to clients a terminate moved there, so the foreground is untouched.
   - A client silent for 31 s while switched away still gets its EndSession or queued SaveYourself, then Stop/Die.

**Implementation conditions**

- **C1:** finding 1, in DESIGN before code.
- **C2:** P7, P8 and P9 keep END_SESSION open and check that cinnamon-session is alive (finding 2).
- **C3:** P11 precondition check, or the EXIT row recorded as untested (finding 3).
- **C4:** EXIT calls `csm_quit()` unconditionally, or the handler-find check, and the claim is reworded (findings 4 and 5).
- **C5:** the items in findings 6, 7 and 9.
- **Also:** P4 resets `disable-log-out` in teardown; P3 records how the logout was confirmed (finding 8); finding 8 goes to the board as an existing bug.
