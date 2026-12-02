# Design Challenger, round 3 (2026-12-01)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 3, dc-round1/2.md, the logs, the patched +unity8 tree and Unity's GnomeSessionManager.cpp.

VERDICT: REVISE

Line numbers are from the patched +unity8 tree. Unity line numbers are from the base checkout `/home/claude/unity-distro/packages/unity` (+unity11); re-check them against live.

**Blocking**

1. **When the user comes back during the grace, Unity's lock lags, and compiz's reply decides inside that lag. This breaks T5, T6 and DC round 2 finding 6.**
   - logs/13 (M2 rerun): `activate` at 433.74, Active=yes with LockedHint=no at 434.10, LockedHint=yes only at 435.33. That leaves about 1.2 s in which the session counts as "present".
   - compiz answers its old query SaveYourself about 0.3 s after VT enter. That reply goes through `_handle_client_end_session_response` → `query_clients == NULL` → `query_end_session_complete` (:3160-3162). That call removes the grace timer (:1375-1378) and decides at once.
   - The decision is "present", so the foreground path runs: `open_shell_dialog` (:1343-1351). The dialog opens just before Unity's lock screen comes up.
   - T5's brief activation hits the same window. If that Open then times out, `launch_gtk_dialog` cancels and spawns the Gtk dialog (:4061-4065). That is the original bug again.
   - So "the user sees the normal outcome when the grace ends" is false: the grace almost never reaches its end once the user is back.
   - **Required:**
     - While the grace timer is running, `query_end_session_complete` must not take the dialog branch unless the session has been present without a break for at least N s (N ≥ 3 s, from the 1.2 s measured). Otherwise leave the grace timer running.
     - When the grace ends, treat a session that has not settled as not present.
     - The silent :1314 outcome may still run early, with the gate.
     - When Open fails and the session is now not present, call `cancel_end_session_unattended` instead of `launch_gtk_dialog`.

2. **The :1314 branch ignores `shell_dialog_open`. Gate (b) can then leave Unity's dialog live.**
   - Scenario: an Open with JIT or app inhibitors succeeds in the foreground. The user then switches away (light-locker) or Unity's idle lock comes up. A late reply removes the last JIT (:3155). We reach :1314, then the gate, then `cancel_end_session`.
   - `cancel_end_session` (:1078-1110) never clears `shell_dialog_open`. `close_end_session_dialog` (:4009-4045) never sends Close to Unity.
   - The result is RUNNING with Unity's dialog still up and `shell_dialog_open` TRUE. Condition 1 is broken.
   - A click on that stale dialog sends Confirmed*. `on_shell_dialog_signal` (:4194-4209) then runs `do_inhibit_dialog_action`, which sets FORCE and calls `end_phase` from RUNNING (:1281-1285).
   - With logind "yes" (Unity lock: still Active), or for a logout, :1314 instead ends the session with no click while the user's dialog is up. The design's own rule says that answer "belongs to the user".
   - **Required:**
     - When `shell_dialog_open` is set, :1314 must not call `end_phase`, ask the gate or cancel; it waits for the shell's signal. This is the second bullet of DC round 2 finding 5, which the round-3 map dropped.
     - This is mandatory for `! present`. It is recommended in the foreground as well.
     - Also clear `shell_dialog_open` in `cancel_end_session` and in `do_phase_end_session`.

3. **Patch 3's forced end can still be undone, or turned into a poweroff.** After `csm_manager_terminate` the session is in END_SESSION with `logout_type = LOGOUT`, but:
   - **A late or queued `ConfirmedShutdown`/`ConfirmedReboot` from Unity.** `shell_dialog_open` is still TRUE, so it sets `SHUTDOWN_INTERACT` (:4199-4204) and calls `do_inhibit_dialog_action` → `end_phase`. EXIT then calls PowerOff (:504-520). That contradicts the design's line "never turns into a poweroff".
   - **A `Canceled` signal, or an XSMP `InteractDone(cancel)` from a client granted interaction in QUERY.** Either calls `cancel_end_session` (:3115-3117, :4189). Its guard is only `phase < QUERY` (:1081), so END_SESSION goes back to RUNNING. The SIGTERM is lost: `term_or_int_signal_cb` returns FALSE, which removes the source (main.c:108-117).
   - **The dialog interface's Restart/Shutdown (:2716-2724).** `request_reboot`/`request_shutdown` overwrite `logout_type` and call `end_phase` (:3858-3880).
   - This is also my answer to Q3: the order is fine (the sync Open blocks the main loop, so the signal source runs after it), but a latch is needed.
   - **Required:** a terminating latch.
     - `csm_manager_terminate` clears `shell_dialog_open`, `shell_dialog_wanted` and `dialog_action`.
     - Once latched, these do nothing: `cancel_end_session`, `on_shell_dialog_signal`, `do_inhibit_dialog_action`, and the dialog interface's request_* calls.
     - `csm_manager_quit` keeps LOGOUT.
     - Add a test: SIGTERM with Unity's dialog open, then send Confirmed*.

**Non-blocking**

4. **Unity can still hold a pending action (Q1).**
   - Unity's own `Logout()`/`Reboot()`/`Shutdown()` set `pending_action_` before calling us (GnomeSessionManager.cpp:767, 808, 834).
   - If such a request is cancelled without an Open, `pending_action_` stays set. A later external NORMAL request for the same action, from the session manager with no inhibitors, is then confirmed at once (:365-381).
   - Fix the claim in the design that nothing is pending in Unity, test this case, and put a Unity-side reset in the backlog.

5. **Presence fallbacks are not specified.**
   - The LockedHint cache itself is fine. The proxy is created with `G_DBUS_PROXY_FLAGS_NONE` (csm-systemd.c:430-437), so properties are cached, and logind emits PropertiesChanged for LockedHint.
   - Specify what happens with no session proxy: no session was found (counts as active), or after SessionRemoved (:576-584). Suggested: `is_active && (proxy ? !LockedHint : TRUE)`.
   - Specify ConsoleKit's version of the strict gate helper.

6. **Condition 2 is only partly met.**
   - A gate cancel has no blockers by definition, and the requester is not recorded anywhere. Record the caller's sender and pid at Logout/Request*/Shutdown/Reboot (or the XSMP client id for logout-request) and log it.
   - When the session is not present, the "Not responding" JIT inhibitors are skipped (:1442-1444). So the warning must list the clients dropped by the grace (the silent list) as not responding.

7. **Placement of 2(a).** The cancel must sit inside `if (shell_dialog_wanted || !end_session_dialog_is_shown)` (:1343), with the `shell_dialog_open` exception checked first. Otherwise the Cinnamon and Gtk-shown path changes.

8. **Tests.**
   - **T8:** `systemctl --user kill` signals every process in the unit by default, so it tests a mass client exit, not `csm_manager_terminate`. Use `--kill-whom=main` and confirm cinnamon-session is the unit's MainPID. For `terminate-session`, check that the "was removed" line and the terminate action are in the journal before X goes away.
   - **T1:**
     - The request must be sent without creating a logind session; `sudo` or `runuser` through pam_systemd creates a seatless active session, so logind answers "yes".
     - At gate time, record `list-sessions` and `show-user mike -p State`.
     - Assert that the warning says "challenge".
   - **T5/T6:** redo them against finding 1, with the return timed so that compiz's reply lands in the LockedHint lag.
   - **New tests:** add tests for findings 2 and 3.
   - **compiz after the cancel:** check after return for a SaveYourself ping-pong with compiz. `csm-xsmp-client.c`:1257 tests `next_save_yourself` for truth, but its idle value is -1. With 2B, a compiz late `SaveYourselfDone` now follows every cancel.

9. **Forced logout on SessionRemoved while RUNNING.** This is acceptable: the session is gone, and the candidate rules make sure it was ours. But `csm_manager_logout` refuses under lockdown (:3222-3228), so `terminate` should bypass the lockdown check.

10. **Last-client exit while still in QUERY** (more likely with finding 2's wait), with a reboot type, reaches EXIT. There Reboot is refused and `csm_quit` runs. Downgrade to LOGOUT when the session is not present.

11. **EA (patch 4) is sound.**
    - `end_phase` clears `phase_timeout_id` (:549-552).
    - The ids are cleared in the right places.
    - Use the same "settled present" predicate as in finding 1.

**Answers to the three questions**

1. **Is `cancel_end_session_unattended` → `cancel_end_session` enough?** Within (a) with the exception, yes:
   - JIT inhibitors are removed; app inhibitors stay, which is correct.
   - `start_phase` clears `query_timeout_id` (:1528-1531).
   - `query_grace_used` is reset on the next query (:1506).
   - No Gtk dialog process is started.

   It is not enough overall: see findings 2 (gate (b) with Unity's dialog open) and 4 (Unity's pending action).
2. **LockedHint from the proxy cache:** reliable as a cache, and it covers light-locker through Active=no. But Unity sets LockedHint about 1.2 s after activation, which is exactly when compiz's reply decides (finding 1).
3. **SIGTERM during a sync Open:** the order is fine. The latch in finding 3 is still needed.
