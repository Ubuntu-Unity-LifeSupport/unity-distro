# Design Challenger, round 4 (2026-12-12)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 4, dc-round1-3.md, the logs, the patched +unity11 tree and Unity +unity18's source.

VERDICT: REVISE

Round 4 closes round 3's finding 2 for the light-locker case. Finding 1 is only half closed: the early return guards the grace, but the same settle rule now cancels requests from a user who is in front of the machine, and the "Open failed, no longer settled" check reads stale state. Line numbers refer to the +unity11 tree; the design's references check out.

**Blocking**

1. **"Present but not settled" is treated as "absent", and nothing re-evaluates once the session settles.**
   - `csm_manager_is_settled_present()` is computed only when asked, with no timer.
   - **Request within 3 s of an unlock or activation, all clients answer within the 1 s query timer** (csm-manager.c:1623). The 1 s timer goes into `query_end_session_complete` with `query_grace_used` FALSE, so there is no early return. Rule 3 then cancels a request from a user who is at the screen, and the warning says "the session is locked/inactive", which is false.
   - **Same request, a client slower than 1 s.** The grace condition `! settled` starts 30 s of grace. The dialog appears only at grace end.
   - **Back during the grace and settled.** Nothing fires until the grace timer does, up to 30 s later.
   - **Rule 1's wait on return.** Nothing re-runs either, so Unity's dialog keeps its old inhibitor state. `emit_inhibitor_info_to_dialog` (:1395-1410) only reaches Cinnamon's skeleton; Unity refreshes only on a new Open (GnomeSessionManager.cpp:436-445).
   - **Required:**
     - Use three states:
       - absent (`! present`): grace, then cancel;
       - present but not settled: defer, never cancel;
       - settled.
     - Arm a one-shot timer at `present_since + 3 s`, re-armed on every presence change. When it fires in QUERY with `query_clients == NULL`, it re-runs `end_session_or_report_inhibitors`.
     - The grace condition becomes `! present`. A present-but-unsettled session at the 1 s timer waits for the settle timer.
     - The reason text exists only for absent.
     - Add a test: a request 0.5–2 s after unlock gets the normal dialog within about 3 s, with no cancel.

2. **The "Open failed and no longer settled" fallback reads stale presence.**
   - `open_shell_dialog` makes a synchronous call with timeout -1, about 25 s (:4450-4456).
   - logind's PropertiesChanged is delivered through the main context, which a sync call does not run. So `is_active`, `LockedHint` and `present_since` still hold their pre-Open values when the fallback is chosen.
   - The realistic way to get the timeout is exactly the user switching away mid-Open (compiz gets suspended). That case reads "settled" and takes `launch_gtk_dialog`, which cancels and spawns the Gtk dialog (:4255-4258). That is the original bug.
   - **Required:**
     - After a failed Open, re-read `Active`/`LockedHint` synchronously (`Properties.GetAll` on the session, short timeout), or decide in an idle callback after the queued signals have been dispatched.
     - Treat a timeout or NoReply as "nobody can answer" unless a fresh read says settled.
     - Add a test: switch to the greeter while Open is in flight. Use bpftrace on `open_shell_dialog`'s return and on `launch_gtk_dialog`.

**Non-blocking (required text or test changes)**

3. **The table and T1/T2 mix up three methods.**
   - `org.gnome.SessionManager.RequestShutdown`/`RequestReboot` call `request_*` directly (:2481, :2505). With the grace, compiz is silent and no JIT inhibitor is added, so the request reaches the silent branch and the gate. "challenge" applies only here.
   - Unity's own `Shutdown()`/`Reboot()` call csm's `Shutdown`/`Reboot`. That goes `show_shutdown_dialog` → `shell_dialog_wanted` (:4516-4526, :4489-4503) → rule 3, which cancels whatever logind says. Row 2 ("logind yes → powers off") is false for these.
   - `com.canonical.Unity.Session.RequestShutdown` never reaches csm (SessionDBusManager.cpp:144-146). Unity shows its own dialog, which will still be up on return; this is a Unity-side leftover.
   - Name the exact method in T1/T2 and fix rows 1–2.
   - With Unity's lock, compiz keeps running and answers within 1 s, so there is no grace: the cancel is immediate. Rows 4–5 overstate the 30 s.

4. **Unity's lock cancels the shell's request itself.**
   - Every Unity lock path goes through `PromptLockScreen` → `EnsureCancelPendingAction` → `Canceled` (GnomeSessionManager.cpp:648-651, 546-551). csm then runs `cancel_end_session_full(TRUE)` with no warning and no requester logged.
   - `OnLockScreenRequested` also hides the dialog (unityshell.cpp:3875).
   - So row 8 and T7 ("on return the dialog is there") hold only for a lock that light-locker starts itself. Split T7 into those two variants. Consider logging the requester on a shell `Canceled` while not settled.

5. **Rule 1 can hang.**
   - Unity has no countdown: the timer argument 60 is read but never used (GnomeSessionManager.cpp:372).
   - If compiz restarts while csm waits, `shell_dialog_open` stays TRUE for good. The session sits in QUERY, and every later Logout/Shutdown gets NotInRunning. Rule 1 extends this from NORMAL to every mode.
   - Watch the name owner on `shell_dialog_proxy`. If it is lost while the dialog is open, clear `shell_dialog_open` and cancel unattended.

6. **The gate can see csm's own inhibitor.**
   - Any app inhibitor with the SUSPEND flag makes csm hold a logind `sleep:shutdown` block or block-weak inhibitor (csm-systemd.c:965-997). It is dropped only at EXIT (:524).
   - During QUERY, CanPowerOff may then say "challenge" through ignore-inhibit (auth_admin_keep even when active), while EXIT would succeed. T8 as written would accept that false cancel.
   - Evaluate the gate as EXIT will, or make T8 compare against the real EXIT.
   - The gate must return FALSE when `sd_proxy` is NULL, and must use a 5000 ms timeout, not the G_MAXINT the existing `can_*` use (:648-652).

7. **Property plumbing.**
   - Read `LockedHint` from the proxy cache at construction, next to `Active` (:443-448).
   - Handle `LockedHint` arriving in `invalidated`.
   - On SessionRemoved, keep `locked`'s last value, as `active` does (:576). Resetting it to FALSE can flip presence to yes and arm `present_since` while the session is being torn down.
   - "Settled at construction" must be a flag, not `present_since` arithmetic: the monotonic clock can be under 3 s.

8. **Requester record.**
   - Record it after the NotInRunning and lockdown checks (:2322-2337), so a refused second request does not overwrite the first.
   - The 1 s synchronous `GetConnectionUnixProcessID` inside a method handler blocks the main loop. Accept that, or make the call async.

9. **Tests.**
   - T5 with light-locker leaves `LockedHint=yes`, so it never exercises the settle rule. Run it with Unity's lock, and prove compiz's reply landed inside the window (timestamps of the `query_end_session_complete` probe against the Active change). Otherwise it passes vacuously.
   - T9: say how the last client exit is caused (stopping the clients' units with systemd). No crafted input.
   - Behaviour change to test and document: the power key on Unity's lock screen, if unity-settings-daemon calls csm `Shutdown`. Today it gets Unity's dialog (logs/23); with +unity12 it gets a silent cancel.
   - Everything else is runnable with passive tools.

**Answers to the questions**

1. A timed settle is right. "The first LockedHint change after activation" never comes when the user returns unlocked, or with light-locker, where `LockedHint` is already yes. Keep 3 s from the later of `Active=yes` and `LockedHint=no`, but make it an armed timer that re-evaluates (finding 1), not a lazy check.
2. Waiting is acceptable. Unity's own lock already cancels, and light-locker leaves the dialog the user saw. Two conditions: when the session settles, re-evaluate, so a NO_CONFIRMATION request with nothing inhibiting goes on once the user is back (upstream behaviour); and add the shell-vanished escape from finding 5.
3. Returning FALSE is acceptable, but upstream will prefer this: ConsoleKit2 has logind-style `CanReboot`/`CanPowerOff` returning "yes"/"challenge". Call those, pass only "yes", and return FALSE when the call fails (old ConsoleKit). Never fall back to the lenient `can_*`, which count "challenge" as yes (csm-consolekit.c:632, :669).
