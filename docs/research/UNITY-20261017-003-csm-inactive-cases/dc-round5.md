# Design Challenger, round 5 (2026-12-12)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 5, dc-round1-4.md, the logs, the patched +unity11 tree, Unity +unity18's and unity-settings-daemon's source.

VERDICT: REVISE

Round 5 closes round 4's blocking findings 1 and 2. Notes 3, 4, 5, 6, 7, 8 and 9 are answered in the text. Two new defects in patch A/B's timer rules leave the session stuck or wrong for a user who is at the machine. Both are text-level fixes, so round 6 can be short. Line numbers are from the +unity11 tree.

**Blocking**

1. **Removing the settle timer in `end_phase`/`cancel_end_session_full` leaves the state UNSETTLED for good.**
   - The design says "`query_deferred`, the settle timer and the grace are all cleared in `cancel_end_session_full` and `end_phase`."
   - Every request enters QUERY through `end_phase` from RUNNING: `request_logout`, `request_shutdown` and `request_reboot` all call `end_phase` (csm-manager.c:4056, :4067, :4106; RUNNING case :569-574).
   - So a request made while UNSETTLED removes the only thing that ever sets SETTLED. The state stays UNSETTLED with no timer. Patch B then sets `query_deferred` and nothing re-runs the decision. The session sits in QUERY, and every later request gets NotInRunning (:2322-2329 etc.).
   - The same happens after a cancel (the user's own dialog cancel) inside the 3 s window. EA's `skip_silent` then stays "not SETTLED" for good.
   - **Required:**
     - The settle timer belongs to presence. Only a presence change and finalize remove it.
     - `end_phase` and cancel clear only `query_deferred` (the grace is `query_timeout_id`, which `end_phase` already removes at :549-552).
     - The settle callback sets `settle_timeout_id = 0` first. Otherwise a nested ABSENT from `csm_system_refresh_presence()` inside the Open-failure path calls `g_source_remove` on the source that is being dispatched.
     - Add a test: cancel the dialog within 3 s of an unlock, then make a request 10 s later and get the normal dialog.

2. **The settle timer re-runs the decision without any condition, ahead of the normal 1 s query timer.**
   - "When the settle timer fires ... in QUERY_END_SESSION it calls `query_reevaluate`", and `query_reevaluate` runs `_on_query_end_session_timeout` at once whenever clients are unanswered.
   - Take a request made 2.9 s after an unlock. The settle timer fires 0.1 s into the query, so every client gets a "Not responding" JIT inhibitor (:1544-1586) before it had its 1 s.
   - Later replies then come back through :3284-3285 into `query_end_session_complete`, because `query_clients` is already NULL. That re-Opens Unity's dialog with a changing inhibitor list.
   - **Required:**
     - The settle timer calls `query_reevaluate` only when `query_deferred` is set, or the grace is pending (`query_grace_used && query_timeout_id`), or `shell_dialog_open` is set (rule 1's wait, T7a). Otherwise the running 1 s timer decides.
     - Add a T13 run with the request at 2.5-3 s.

**Non-blocking (apply in text or code)**

3. **The shell-vanished escape misses an owner handover and has no UNSETTLED rule.**
   - Unity owns `org.gnome.Shell` with `G_BUS_NAME_OWNER_FLAGS_NONE` (GLibDBusServer.h:87, GnomeSessionManager.cpp:105). A second compiz queues for the name, so on `unity --replace` the bus may move ownership straight from the old owner to the new one without passing through NULL.
   - Record the unique owner at Open, and treat any change away from it as vanished.
   - Say what happens in UNSETTLED. Cancelling as in SETTLED is fine.

4. **The last-client exit gate contradicts 2B for dialog requests.**
   - In ABSENT with `shell_dialog_wanted`, which covers Unity's own Shutdown, a "yes" gate reboots without any confirmation.
   - Make it LOGOUT whatever the gate says.
   - Apply the gate only in QUERY_END_SESSION (:2702, :3086 fire for any phase ≥ QUERY). In END_SESSION the decision has already been taken.

5. **The presence plumbing needs a single derived value.**
   - In `session_proxy_properties_changed`, store both `Active` and `LockedHint` under `g_object_freeze_notify` before notifying.
   - In the manager, act only on a change of the derived presence. A `notify::locked` while inactive must not re-arm the timer.
   - Add a guard so the presence handler does not call `query_reevaluate` while a decision is running. Today only "deferred is clear" protects the Open-failure refresh.

6. **The request table is incomplete.**
   - Add `Logout(0)`: with logout-prompt on it goes to `show_logout_dialog` and wants a dialog; with it off it is a silent NORMAL logout (:4543-4566).
   - Add `Logout(2)`, which is FORCE.
   - Add the XSMP logout-request, which maps to NORMAL or NO_CONFIRMATION (:3433-3451).
   - `RequestShutdown` and `RequestReboot` have no lockdown check (:2466-2512). The phrase "after ... lockdown checks in each entry point" should say so.

7. **Requester record.** The asynchronous `GetConnectionUnixProcessID` reply must be matched to its request (a generation counter). A late reply for a cancelled request must not fill in the next one.

8. **Tests.**
   - T5 must name a request that needs a dialog. With an external `RequestShutdown`, the session is Active once it is locked, logind's gate is probably "yes", and the correct result is a power-off, not a cancel.
   - T15: `unity --replace` is the handover case from finding 3. Record `NameOwnerChanged` with dbus-monitor.
   - Everything else is runnable with passive tools. T9 and T14 have honest "review only" fallbacks.

9. **Code side checked against Unity.**
   - Unity's own Shutdown/Reboot set `pending_action_` OWN (GnomeSessionManager.cpp:935-937).
   - csm's unattended cancel sends Close, which resets it (:479-490). Unity's lock clears it through `EnsureCancelPendingAction` (:546-551, :650) while csm's `shell_dialog_open` is still FALSE, so `on_shell_dialog_signal` ignores the Canceled (:4377).
   - csm's later decision in ABSENT then cancels. Both sides end up empty, so this is consistent and needs no change.

**Round 4 findings**
- 1 and 2 are closed by the three states and by `refresh_presence`, subject to findings 1 and 2 above.
- 3 is closed, except for the gaps in finding 6.
- 4 and 5 are closed, with finding 3 above.
- 6 is closed: strict gate, 5000 ms timeout, NULL `sd_proxy` gives FALSE, M1.
- 7 is closed. Keeping `locked` across SessionRemoved is right.
- 8 is closed, with finding 7 above.
- 9 is closed. T5 now uses Unity's lock and proves the timing window.

**Answers to the questions**

1. **Cancelling in SETTLED when the shell vanishes is right.** A Gtk fallback would go through `launch_gtk_dialog`, which cancels the request anyway (:4255-4258). It would then show a second dialog to a user whose shell just restarted. A plain cancel with a journal line, after which the user asks again, is simpler and leaves nothing behind. Cancel in UNSETTLED as well.

2. **M1 is enough, with two conditions:**
   - It includes a run where logind would otherwise answer "yes" (in the foreground, or with mike's ssh session open). With "challenge" as the baseline the lock cannot make a visible difference.
   - It records `systemd-inhibit --list` showing csm's lock in mode block-weak.

   Do not drop the lock before asking. EXIT drops it anyway and takes a delay lock in its place (csm-systemd.c:520-522). Dropping it in the gate would leave suspend uninhibited after a cancel, unless the lock is taken again: something left behind.

3. **No decision point is missing from patch B's list**, apart from the settle-timer condition in finding 2. Three nearby events are rightly left out:
   - an inhibitor going away (`on_store_inhibitor_removed`, :3676) decides nothing, which is why the grace timer is kept running;
   - the shell's Confirmed*/Canceled answers are the user's own decision;
   - late replies after the 1 s timer already reach `query_end_session_complete` through :3284.

   The one place that needs a rule is the owner-change escape in UNSETTLED (finding 3).
