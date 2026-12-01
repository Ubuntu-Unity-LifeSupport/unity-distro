# Design Challenger, round 2 (2026-12-01)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 2, dc-round1.md, the logs and the patched +unity8 tree.

VERDICT: REVISE

Round 1 findings 1, 3, 4 and 5 are only partly closed. Finding 2 is closed only for the timer path; compiz's own resume reply and the patch-1 activation path both get around it (findings 1 and 5 below). The new mechanisms (the per-call hold, the release, the re-Open, the hook and terminate) also bring in new ways to cancel, or to go ahead without the user's confirmation.

Line numbers are for the +unity8 tree. Unity line numbers are for `/home/claude/unity-distro/packages/unity/UnityCore/GnomeSessionManager.cpp` (base checkout, last touched at +unity11; live is +unity14, so re-check them).

**Blocking**

1. **The hold is re-checked against `active` on every call, so it is not sticky.** Design: "both only when ! active". After the grace, compiz's query SaveYourself is still unanswered. When compiz resumes, about 0.3 s after VT enter, its SaveYourselfDone reaches `_handle_client_end_session_response`, then `query_end_session_complete` (:3160-3162), while `active` is already TRUE and before the 2 s release fires.
   - For an (a)-hold, this calls Open at about +0.3 s. If light-locker makes the activation brief, Open times out and falls through to the Gtk dialog and the cancel (:1354-1360, :4063-4065). That is round-1 finding 2 again.
   - For a (b)-hold, it takes the :1314 early return. The gate is skipped because the session is active, so `end_phase` runs.
   - **Required:** while `end_session_held` is set, `end_session_or_report_inhibitors` may only (i) go on silently when the :1314 conditions hold, plus the strict "yes" for reboot/shutdown, or (ii) stay held. Only the release may open a dialog.

2. **A (b)-hold never shows a dialog on return.** At release, `shell_dialog_wanted` is FALSE and nothing inhibits, so the :1314 early return runs. The session is active, so the gate is skipped and `end_phase` runs. With `implicit active = yes`, logind authorizes PowerOff.
   - The machine powers off about 2 s after activation, behind the lock screen, with no confirmation. That contradicts the "challenge" row of the table and T2.
   - **Required:** a (b)-hold must set a confirm-on-release mark (for example `shell_dialog_wanted = TRUE` when the shell dialog is available), so the release asks the user.

3. **Fact 9's mechanism is very likely the test harness, so T1 would pass for the wrong reason.**
   - logs/13 lists `10 1000 mike - 3950 user - no -`: mike's own ssh session. It has no seat, and logind always counts a seatless session as active.
   - polkitd imports `sd_uid_get_state`/`sd_uid_get_display`. polkit's systemd session monitor counts a session as active when any of the user's sessions is active (uid state "active"); that part is from memory of polkit's source, not checked here.
   - So mike's "yes" comes from the ssh session, not from admin rights. This matches every row: utest's tty session is inactive (challenge), and a remote ssh session is not local (challenge).
   - In real use, with no other session for mike, an admin gets "challenge" and every switched-away reboot/shutdown is held.
   - **Required:**
     - re-measure `CanPowerOff` with no other mike session, driving the request from root or utest, and record `loginctl show-user mike -p State`;
     - fix the Expected-behaviour table (whether the user is an admin is not what decides);
     - split T1: (i) no other session, so the request is held; (ii) mike's ssh session open, so the guest powers off.

4. **A second Open auto-confirms in Unity.**
   - In Unity, an Open for the pending action, from the session manager, with `inhibitors_shown_` set, goes straight to ConfirmShutdown/ConfirmReboot/ConfirmLogout (:365-380).
   - Unity handles an Open that timed out later (the stale dialog in logs/02).
   - So "Open failed, inactive again: re-hold" followed by a later release that opens again makes cinnamon-session receive Confirmed*. `do_inhibit_dialog_action` then sets FORCE (:1284) and the session ends with the app inhibitors ignored and no click from the user.
   - The same happens when a late reply arrives while Unity's dialog is open and the user has switched away. `end_session_dialog_is_shown` ignores `shell_dialog_open` (:3944-3956), so (a) holds, and the release opens a second time.
   - **Required:** never call Open twice for one request.
     - If `shell_dialog_open` is set, do not hold or re-open; wait for the shell's signal.
     - On an Open timeout, either keep accepting the shell's signals (do not clear `shell_dialog_open` at :4263 on this path) or cancel cleanly. Not re-hold followed by another Open.

5. **Patch 1's activation fire skips the release rules.** Calling `_on_query_end_session_timeout` right at activation adds "Not responding" inhibitors for compiz (:1446-1468) and calls the sync Open at about 0 s.
   - With a brief light-locker activation, that ends in the Gtk dialog and the cancel (:1354-1360, :4063).
   - For a NORMAL request: compiz answers, its JIT inhibitor is removed (:3155), and :1314 is reached with `shell_dialog_wanted` already cleared (:1348) and nothing inhibiting. So `end_phase` runs and the request goes ahead without the confirmation that was asked for.
   - **Required:**
     - activation during the grace must use the same debounced release (cancel the grace timer, hold, release);
     - :1314 must not end the phase while `shell_dialog_open` is TRUE;
     - T8's expectation must change accordingly.

6. **The release opens the dialog while Unity's lock screen is up.** logs/14 shows LockedHint=yes at +1.2 s, so the 2 s release fires while locked.
   - Neither Unity's Open nor `SessionController::Show` (`shutdown/SessionController.cpp`:87-114: grabs, `SetAlwaysOnFrontWindow`) checks the lock.
   - "The lock screen covers it" is unverified. The dialog may end up above the lock screen (logout or shutdown of a locked session without a password), or shown without its grabs.
   - **Required:** release on `Active && !LockedHint`. `csm-systemd` already proxies the Session object (:428-450). Otherwise, evidence from T3b that the dialog cannot be used over the lock screen.

7. **The inhibitor-removed hook is re-entrant, and the order in `cancel_end_session` is not specified.**
   - `cancel_end_session` removes JIT inhibitors at :1094. If the hold is still set there, the hook calls `end_session_or_report_inhibitors`, then `end_phase`, then END_SESSION, and clients are sent EndSession. Then the cancel goes on to RUNNING (:1102-1109).
   - That path is reachable: the design sets `dialog_action` precisely so that Cancel works while held. An XSMP cancel also gets there.
   - The hook also fires inside `_disconnect_client` (:2423, before :2453, with the client still in the store until :2964) and inside the response path (:3155, before :3160).
   - **Required:**
     - the hook schedules a guarded idle, whose source is removed with the hold, instead of calling synchronously;
     - `cancel_end_session` clears the hold first, before :1091.

8. **SIGTERM or SessionRemoved before the hold is taken are lost.** During the 30 s grace, during the release's Open, or in QUERY with a dialog open, `csm_manager_logout` returns NotInRunning (:3215), and session-removed is acted on "only when held".
   - The hold taken afterwards then has no end: no second notice comes (fact 8). That is SIGKILL after 90 s, or never if user@1000 stays up.
   - **Required:** `csm_manager_terminate()`/session-removed apply in any QUERY_END_SESSION sub-state: set FORCE and LOGOUT and call `end_phase`, or latch the request and act on it when the hold would be taken.

**Non-blocking**

9. **Gate details.**
   - Use a bounded timeout in the strict helper; the existing `can_*` use G_MAXINT (`csm-systemd.c`:646-652, 678-684). Treat an error or timeout as "hold".
   - Cover all four reboot/shutdown types.
   - The gate is asked while cinnamon-session's own `sleep:shutdown` block-weak inhibitor is held (taken for SUSPEND-flag app inhibitors, :974-997). `attempt_stop/restart` drop it before calling (:524, :545). Test that case with a media-player inhibitor.
   - Document the remaining gap between the gate and PowerOff: if PowerOff then fails, `on_shutdown_prepared(FALSE)` calls `csm_quit()` (`csm-manager.c`:473-483), which logs the user out with the machine left up.

10. **Two bypasses remain.** The last-client `end_phase` (:2586-2590, :2965-2969) and the dialog interface's Restart/Shutdown/Logout (:2716-2733) skip both the hold and the gate. While held, refuse the dialog methods, and downgrade a last-client exit to LOGOUT. At the least, document both.

11. **EA.**
    - Clearing the silent list on `notify::active` undoes EA after a brief activation. The inactive check in `_client_end_session` already covers round-1 5a, so clear the list at release instead.
    - The "part 2" branch after the foreach can never run, because `next_query_clients` is only filled by END_SESSION answers (:3164-3172). It is harmless.
    - The `end_phase` after the foreach is otherwise sound; `end_phase` clears `phase_timeout_id` (:549-552).

12. **Patch 1 timing.** There is no race with `query_timeout_id` as such: everything runs on the main loop, and the id is zeroed at :1411, :1375-1378, :545-548 and :1535-1538. Guard on phase == QUERY && `query_grace_used` && id > 0. Finding 5 is the real problem.

13. **The `session-removed` signal.** Install it in `csm_system_default_init` (`csm-system.c`:41-77). ConsoleKit then compiles and simply never emits it.

14. **Unity's own Open semantics.**
    - An Open with no inhibitors makes Unity emit Canceled before it shows its dialog (:351, then :354). cinnamon-session then cancels the request (:4189-4191), and the user's click in Unity's dialog starts it again through Unity's own path.
    - With dialogs suppressed (`InteractiveMode()` false), Unity confirms at once (:332-338).
    - T2 and the (b)-hold release must assert the outcome: a poweroff only after the user's click.

15. **Tests to add or fix.**
    - T1 split as in finding 3.
    - Cancel while held: RUNNING, and no client receives EndSession.
    - SIGTERM, and `terminate-session`, during the grace.
    - A deterministic brief activation instead of relying on the light-locker race (T3c as written cannot be run on demand): `loginctl activate`, then `dm-tool switch-to-greeter` within about 1 s, both during the grace and during a release.
    - A stale Unity dialog followed by a release: no auto-confirm.
    - A suspend-only inhibitor (media) with a switched-away RequestShutdown.
    - A NORMAL request with activation during the grace: nothing goes ahead without a click.

**Answers to the four questions**

1. **Is the strict "yes" the right gate?** Yes, as the gate. But the measurement behind it reflects the ssh session (finding 3), the release skips it (finding 2), and the details in finding 9 apply.
2. **A held reboot/shutdown becomes a logout on SIGTERM or SessionRemoved?** Agreed. EXIT then calls `csm_quit()` (:501-502), with no logind call and no shutdown or system inhibitor changes. It must also apply before the hold exists (finding 8).
3. **Risk from the inhibitor-removed hook?** Yes. It re-enters and can advance the phase in the middle of a cancel or a disconnect. Use the idle and clear the hold first (finding 7).
4. **Anything still missing?** Yes:
   - a sticky hold (finding 1);
   - honouring `shell_dialog_open`, with a single Open per request (findings 4 and 5);
   - confirmation on release for a (b)-hold (finding 2);
   - releasing on unlock rather than on activation (finding 6);
   - the two bypasses (finding 10).

   On the `logout_type` re-check after a release: at release the gate is skipped because the session is active, which is safe only once finding 2 is fixed.
