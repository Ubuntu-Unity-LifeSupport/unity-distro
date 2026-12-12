# UNITY-20261017-003 part 2: end-session requests in a session nobody is in front of (cinnamon-session +unity12)

Agent B. **Round 4**, 2026-12-12. No code yet.

History:
- Rounds 1-3 were REVISE (dc-round1.md, dc-round2.md, dc-round3.md). Round 3's design covered both tasks; it is in git
  history (`git show 7f19ba1:docs/research/UNITY-20261017-003-csm-inactive-cases/DESIGN.md`).
- C split the work on 2026-12-01. Part 1 (EA, the forced end with the terminating latch, DC round 3 finding 3) shipped
  as cinnamon-session +unity9 under UNITY-20261129-001.
- Since then:
  - +unity10 (UNITY-20261201-007, -006): Close to the shell on every cancel not from the shell; a confirmed NORMAL
    request waits for the shell's answer.
  - +unity11 (UNITY-20261017-001): autostart entries handled by systemd.
  - unity +unity17 resets Unity's `pending_action_` (UNITY-20261201-006). unity +unity18 makes the end-session
    dialog take input after a return from another VT (UNITY-20261212-003).
- This round is part 2 only, rebased on the live **6.4.2-1+unity11** (unity/resolute 56c1f79). Line numbers below are
  from that patched tree.

## What is still wrong on +unity11

+unity8's grace (`_on_query_end_session_timeout`, csm-manager.c:1516-1594) applies only to `NO_CONFIRMATION`
(:1528-1541). Everything else in an inactive session still reaches a dialog nobody can see. The facts are
re-checked against +unity11; the measurements are in README.md and logs/.

1. **RequestReboot/RequestShutdown and Unity's own Reboot/Shutdown in an inactive session.**
   - `request_reboot`/`request_shutdown` (:4046-4068) leave `logout_mode` NORMAL, and on Unity `shell_dialog_wanted`
     is set (:4489-4503). So no grace applies.
   - The dialog branch (:1453) then calls a synchronous Open. compiz is suspended, so Open times out after about 25 s.
     `launch_gtk_dialog` then cancels (:4255-4258) and spawns the Gtk dialog. On return, stale dialogs are waiting
     (logs/02-07).
2. **A late refusal**: `is_ok=FALSE` (:3245-3277) or an InteractRequest that is never completed. This gives a JIT
   inhibitor, which leads to the dialog path.
3. **An application's own logout inhibitor** leads to the dialog path as well.
4. **logind does not reboot or power off for a switched-away session without asking.** CanReboot/CanPowerOff say
   "challenge" (fact 9 of round 3, logs/20). If cinnamon-session went on anyway, EXIT's call would be refused and
   `on_shutdown_prepared(FALSE)` would `csm_quit()`. The user is logged out and the machine stays up.
5. **Unity's lock lags the activation by about 1.2 s** (logs/13: Active=yes, then LockedHint=yes 1.2 s later).
   compiz answers its old query SaveYourself about 0.3 s after VT enter (DC round 3, finding 1).

## Design (round 4)

Three patches on top of +unity11, kept separate for review and upstream.

### Patch A: presence, and a settled presence (DC round 3 findings 1, 5)

- **`CsmSystem` gets a `locked` property** (the interface default is FALSE, csm-system.c:41-77).
  - csm-systemd fills it from the session proxy's cached `LockedHint`. The proxy uses `G_DBUS_PROXY_FLAGS_NONE`
    (:428-437), so the property is cached.
  - `session_proxy_properties_changed` (:155-175) also looks up `LockedHint` and notifies `locked` on a change. Today
    it returns early when `Active` is absent. That return moves, so each property is handled on its own.
  - When there is no session proxy (no session found, :398, or after SessionRemoved, :576-584), `locked` is FALSE.
    Presence is then `active` alone, as DC round 3, finding 5 suggests.
  - ConsoleKit never sets `locked`, so presence there is `active`.
- **"Present"** = `active && ! locked`.
- **"Settled"** = present without a break for at least `CSM_MANAGER_PRESENCE_SETTLE`, 3 s.
  - The manager connects to `notify::active` and `notify::locked`. It keeps `present_since`, a monotonic time:
    - set to now when presence goes from no to yes;
    - set to 0 when it goes to no.
  - At construction it starts as "settled" if present.
  - `csm_manager_is_settled_present()` = present && `present_since != 0` && now − `present_since` ≥ 3 s.
  - 3 s is more than twice the measured 1.2 s lag. With light-locker the session is already LockedHint=yes, or
    Active=no, before the return, so the lag matters only for Unity's own lock.
  - EA's `skip_silent` (:923) uses `! settled` in place of `! active`. This is DC round 3, note 11. Silent clients
    exist only after a grace, so in practice the result does not change.

### Patch B: the grace for every request that is not forced (1A), and no early dialog during it (DC round 3 finding 1)

- **In `_on_query_end_session_timeout`:**
  - The grace condition becomes
    `logout_mode != FORCE && query_clients != NULL && ! settled && ! query_grace_used`.
    The `NO_CONFIRMATION` restriction and the extra `g_object_get` go.
  - The "Not responding" skip (:1555-1559) becomes `FORCE || ! settled`. The clients are recorded as silent, as
    today.
- **In `query_end_session_complete` (:1478):** reached early by a late reply or a disconnect while the grace runs.
  - If the grace timer is still pending (`query_grace_used && query_timeout_id != 0`), the session is not settled,
    and the outcome would need a dialog, return at once. The grace timer is not removed and keeps running.
  - "Would need a dialog" means `shell_dialog_wanted || csm_manager_is_logout_inhibited ()`, or `shell_dialog_open`
    while not settled (see patch C, rule 1).
  - The silent outcome (nothing inhibits, no dialog wanted) may still run early, through patch C's gate.
- **When the grace ends**, an unsettled session counts as not present. compiz's early reply can no longer open the
  dialog inside the lock lag, and a brief activation (T5) cannot either.

### Patch C: in a session that is not settled, cancel instead of asking (2B), with a gate for reboot and shutdown

`end_session_or_report_inhibitors` (:1413-1475) is evaluated in this order:

1. **The shell's dialog is open, and the session is not settled** (DC round 3, finding 2).
   - The answer belongs to the user who saw the dialog, so nothing happens by itself: no `end_phase`, no gate, no
     cancel, in any logout mode. The inhibitor list goes to the dialog as today (`emit_inhibitor_info_to_dialog`).
   - In a settled session +unity10's rule stays as it is: NORMAL waits for the answer, and `NO_CONFIRMATION` goes on
     once nothing inhibits, as upstream does.
   - +unity10 already covers the rest of finding 2: `cancel_end_session_full` clears `shell_dialog_open` and sends
     Close (:1182-1185), and `do_phase_end_session` closes the dialogs (:925).
2. **The silent branch** (:1417-1427): nothing inhibits and no dialog is wanted.
   - Logout: `end_phase`, as today.
   - Reboot or shutdown (`REBOOT`, `REBOOT_INTERACT`, `SHUTDOWN`, `SHUTDOWN_INTERACT`) in a session that is not
     settled: first ask the gate.
     - The gate is a new `csm_system_can_restart_unattended`/`csm_system_can_stop_unattended`.
     - In csm-systemd it calls CanReboot/CanPowerOff with a 5 s timeout, and only "yes" passes.
     - Its ConsoleKit version returns FALSE, because ConsoleKit cannot tell us that no prompt would be needed.
     - If the answer is not "yes", the request is cancelled unattended (below), with the reason "logind would not
       reboot (power off) without asking: <answer>".
   - In a settled session nothing is gated, as today.
3. **The dialog branch** (:1453), when `shell_dialog_wanted || ! end_session_dialog_is_shown ()`. Rule 1 has already
   excluded an open shell dialog.
   - If the session is not settled, the request is cancelled unattended with the reason "the session is inactive"
     (`active` false) or "the session is locked", followed by "and the request needs confirmation". No Open is made.
   - If the session is settled, Open goes as today. If Open fails and the session is no longer settled, the request is
     cancelled unattended instead of `launch_gtk_dialog`.
   - A Cinnamon or Gtk dialog already shown (`end_session_dialog_is_shown`) keeps today's path. It was opened in the
     foreground (DC round 3, note 7).
4. **The last-client exit** (:2702-2706, :3086-3091) calls `end_phase` with a reboot or shutdown type while the
   session is not settled. It asks the same gate. If the answer is not "yes", `logout_type` becomes LOGOUT, and EXIT
   then quits without a logind call (DC round 3, note 10).

**`cancel_end_session_unattended (manager, reason)`:**

1. A `g_warning` that names:
   - the action;
   - the reason;
   - the requester (below);
   - the blockers: each logout inhibitor's app id and reason, with JIT ones marked, and the silent clients dropped by
     the grace, listed as "not responding" (DC round 3, note 6).
2. A call to `cancel_end_session`, which since +unity10:
   - clears `shell_dialog_wanted` and `shell_dialog_open`;
   - sends Close to the shell (harmless when no Open was made, and it clears any request Unity still holds, DC round 3
     note 4);
   - removes the JIT inhibitors;
   - sends CancelEndSession/ShutdownCancelled to the clients;
   - returns to RUNNING with mode, type and `dialog_action` reset.
3. With `terminating` set, `cancel_end_session` does nothing. That is part 1's latch, and the forced end goes on.

**Requester** (DC round 3, note 6):
- At Logout, Shutdown, Reboot, RequestShutdown and RequestReboot, the manager records the D-Bus sender together with
  its pid and comm (GetConnectionUnixProcessID with a 1 s timeout, then /proc/<pid>/comm).
- At an XSMP logout-request, it records the client id and app name.
- The record is kept until the request ends (`cancel_end_session`, or `csm_manager_set_phase` back to RUNNING).
- It is logged with the warning, and also at g_debug when the request starts.

**Re-entry.** After a cancel the phase is RUNNING:
- late replies return at :3231-3233;
- a client exit outside QUERY/END_SESSION does not reach the response path;
- a late compiz `SaveYourselfDone` after the cancel is checked in T11 (DC round 3, note 8, the "ping-pong" question).

**Not changed:**
- the dialog interface's Restart/Shutdown/Logout (the user's answers in the foreground);
- a second request during QUERY (NotInRunning);
- forced requests: SIGTERM, SessionRemoved, a logind-initiated shutdown (part 1).

**The remaining gap, documented:** the gate's answer can change between QUERY's end and EXIT, about 30 s later. The old
outcome then remains: `csm_quit` with the machine left up.

## Expected behaviour

| case (Unity session, light-locker or Unity's lock) | +unity11 | +unity12 |
|---|---|---|
| switched away, RequestShutdown/RequestReboot (Unity's own or external), no other session of the user (logind: challenge) | Open times out after ~25 s, Gtk dialog and Unity's dialog stale on return | grace 30 s, then cancelled with a warning naming the request, the requester and logind's answer; nothing on return |
| the same with another active session of the user (logind: yes) | the same | grace 30 s, then reboots or powers off |
| switched away, Logout(1), compiz silent | ends after the grace (+unity8/+unity9) | unchanged |
| switched away, NORMAL logout (Unity's Logout) | Open times out, stale dialogs | grace, then cancelled cleanly |
| switched away, an app inhibitor or a late refusing client | stale dialogs | grace; if the blocker is gone by then the request goes on, otherwise it is cancelled cleanly |
| back during the grace, settled unlocked before it ends, blockers left | — | normal dialog at grace end |
| back during the grace, Unity's lock up (inside or after the 1.2 s lag) | — | no dialog over the lock; cancelled at grace end |
| a dialog opened in the foreground, then the user switches away | the dialog waits; a late reply can end or cancel by itself | the dialog waits for the user's answer, whatever the mode |
| foreground (settled) | unchanged | unchanged |

## Tests (target2, a +unity12 build over the live stack)

The light-locker and Unity-lock variants are both run where they differ. The session manager is at least 60 s old
for every test. Requests from outside are sent without creating a logind session (a root systemd timer that runs
the call in mike's user bus, as in logs/20), and `list-sessions` plus `show-user mike -p State` are recorded at gate time (DC round
3, note 8).

| # | test |
|---|---|
| T1 | switched away, Unity's RequestShutdown and then RequestReboot, no other mike session: cancelled after the grace; the warning says "challenge" and names the requester; the guest stays up; return: no dialog, no `cinnamon-session-quit`, Unity holds no request; then a foreground logout works |
| T2 | the same with mike's ssh session open (logind "yes"): powers off; a second run reboots (cold cycles) |
| T3 | an app inhibitor held, switched-away NORMAL logout: cancelled after the grace; the warning names the inhibitor; nothing on return; next foreground logout works |
| T4 | a refusing D-Bus client (EndSessionResponse false) and a held XSMP interaction: as T3, the warning names the client |
| T5 | brief activation during the grace (`loginctl activate`, then `dm-tool switch-to-greeter` within 1 s), timed so compiz's reply lands in it: no Open (bpftrace or dbus-monitor on Open), cancelled at grace end |
| T6 | back during the grace with Unity's lock: no dialog over the lock (Open not called inside the lag); unlocked and settled before the grace ends: the normal dialog |
| T7 | a dialog opened in the foreground with an app inhibitor, then switched away, then the inhibitor released: the session neither ends nor cancels by itself; on return the dialog is there and answers (NORMAL and NO_CONFIRMATION) |
| T8 | a suspend-only inhibitor plus a switched-away RequestShutdown: the gate's answer is recorded and the outcome matches it |
| T9 | last-client exit during the grace with a reboot type: logs out, no logind call |
| T10 | regressions: -014's switched-away Logout(1); EA (only compiz silent); part 1's SIGTERM during the grace; the -003 away scenario; a foreground NORMAL logout, reboot dialog cancel, and Logout(1) |
| T11 | after each cancel, no SaveYourself ping-pong with compiz for 60 s (xtrace or the session log) |

## Questions for the Challenger (round 4)

1. Is a 3 s settle the right fix for finding 1, or should the dialog branch instead wait for `locked` to settle in a
   different way, for example the first LockedHint change after activation?
2. Rule 1 waits in any mode while the shell's dialog is open and the session is not settled. Is waiting forever
   acceptable for a `NO_CONFIRMATION` logout whose dialog the user saw and then left? The alternative is to let it end.
3. Is the ConsoleKit gate returning FALSE acceptable for upstream, or should it fall back to the lenient `can_*`?
