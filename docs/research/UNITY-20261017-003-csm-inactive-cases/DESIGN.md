# UNITY-20261017-003 part 2: end-session requests in a session nobody is in front of (cinnamon-session +unity12)

Agent B. **Round 5**, 2026-12-12 (round 4 REVISE, dc-round4.md). No code yet.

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

## Design (round 5)

Round 4 was REVISE (dc-round4.md). The changes in this round:
- presence has three states, and a settle timer re-runs the decision (finding 1);
- a fresh presence read after a failed Open (finding 2);
- an escape when the shell's dialog vanishes (finding 5);
- the corrected request table and tests (findings 3, 4 and 9);
- the gate details (finding 6), the property plumbing (finding 7) and the requester record (finding 8).

Three patches on top of +unity11, kept separate for review and upstream.

### Patch A: presence in three states (DC round 3 findings 1 and 5; round 4 findings 1 and 7)

**`CsmSystem` gets a `locked` property.** The interface default is FALSE (csm-system.c:41-77).
- csm-systemd reads `LockedHint` from the session proxy's cache at construction, next to `Active` (:443-448).
- `session_proxy_properties_changed` (:155-175) handles `Active` and `LockedHint` each on its own:
  - The early return when `Active` is absent goes.
  - A name in `invalidated` is re-read from the cache. If the cache has no value, the last value is kept.
  - It notifies `active` and `locked` on a change.
- When no session was found (:398), `locked` is FALSE.
- After SessionRemoved (:576-584), `locked` keeps its last value, as `active` does.
- ConsoleKit never sets it.
- **`csm_system_refresh_presence()`**, a new method:
  - csm-systemd calls `org.freedesktop.DBus.Properties.GetAll` on the session object synchronously, with a 1 s
    timeout. It updates `active`/`locked` and notifies on a change. An error keeps the old values and is logged.
  - In ConsoleKit it does nothing.

**The manager's presence state** is one of three:
- `ABSENT`: not (`active && ! locked`).
- `UNSETTLED`: present for less than `CSM_MANAGER_PRESENCE_SETTLE`, 3 s.
- `SETTLED`: present for at least that long.

How the state changes:
- The manager connects to `notify::active` and `notify::locked`.
- On a change to present, the state becomes UNSETTLED and a one-shot `settle_timeout_id` is armed for 3 s. Any earlier
  one is removed first.
- On a change to not present, the state becomes ABSENT, and the settle timer is removed.
- When the settle timer fires, the state becomes SETTLED, and in QUERY_END_SESSION it calls `query_reevaluate`
  (patch B).
- On a change to ABSENT while QUERY_END_SESSION is deferred, it also calls `query_reevaluate`.
- At construction the state is SETTLED if present, otherwise ABSENT. This is a flag set at that point, not a time
  computation.
- The timer is removed in finalize.

Why 3 s: Unity's lock follows activation by 1.2 s (logs/13). With light-locker the session is already locked or
inactive before the return. DC round 4 answered question 1 with this rule.

EA's `skip_silent` (:923) becomes "not SETTLED".

### Patch B: the decision in the query phase (1A, and no decision while the user arrives)

One rule set is applied everywhere the query phase can end:
- the 1 s query timer and the grace timer (`_on_query_end_session_timeout`, :1516-1594);
- the last reply or disconnect (`query_end_session_complete`, :1478);
- the settle timer, and a change to ABSENT while deferred (`query_reevaluate`).

**`_on_query_end_session_timeout`**, when clients have not answered (`query_clients != NULL`) and the mode is not FORCE:
- ABSENT:
  - the grace is unused: start it (30 s), as +unity8 does for `NO_CONFIRMATION`, now for every mode;
  - the grace is used: drop the silent clients and record them (no "Not responding" inhibitors), then complete.
- UNSETTLED: set `query_deferred` and return. No inhibitors are added.
- SETTLED: add the "Not responding" JIT inhibitors as today, then complete.
- FORCE and `query_clients == NULL` work as today.

**`query_end_session_complete`**:
- **A silent logout** (logout type, nothing inhibits, no dialog wanted, the shell's dialog not open) calls
  `end_phase` in any state, as today.
- **Anything else:**
  - ABSENT with the grace timer still pending: return and keep the timer. This is the round-3 requirement.
  - UNSETTLED: set `query_deferred`, remove a pending grace timer, and return. The settle timer or absence decides.
  - Otherwise: remove the timer and call `end_session_or_report_inhibitors` (patch C).

**`query_reevaluate`** (phase QUERY_END_SESSION only; it clears `query_deferred`):
- clients still unanswered: `_on_query_end_session_timeout` runs at once, with any pending timer removed;
- otherwise: `query_end_session_complete`.

A user who comes back during the grace is settled 3 s later. At that point:
- unanswered clients get "Not responding" inhibitors;
- the normal dialog opens, at most 3 s after the return instead of up to 30 s later.

A request made 0.5-2 s after an unlock waits until the session settles, then gets the normal dialog. It is never
cancelled.

`query_deferred`, the settle timer and the grace are all cleared in `cancel_end_session_full` and `end_phase`.

### Patch C: decide (2B), with the gate, rule 1 and the escapes

`end_session_or_report_inhibitors` (:1413-1475) is reached only in ABSENT or SETTLED. Patch B defers UNSETTLED.

1. **The shell's dialog is open (`shell_dialog_open`):**
   - **ABSENT:** nothing happens by itself. There is no `end_phase`, gate, cancel or second Open. The decision is
     re-run when the session settles, through patch B, and then point 1's SETTLED rule applies.
   - **SETTLED:** +unity10 as published. NORMAL asks the shell again without inhibitors and waits for the answer.
     `NO_CONFIRMATION` goes on once nothing inhibits.
2. **The silent branch** (nothing inhibits, no dialog wanted):
   - Logout: `end_phase`.
   - Reboot or shutdown types, ABSENT: ask the gate. Anything other than "yes" means an unattended cancel with the
     reason "logind would not reboot (power off) without asking: <answer>".
   - SETTLED: no gate, as today.
3. **The dialog branch** (`shell_dialog_wanted || ! end_session_dialog_is_shown ()`):
   - ABSENT: an unattended cancel, reason "the session is inactive" or "the session is locked", followed by "and the
     request needs confirmation". No Open is made.
   - SETTLED: Open as today. If Open fails:
     1. call `csm_system_refresh_presence()` (finding 2: the property signals queued during the synchronous Open have
        not been dispatched);
     2. present: today's fallback (`launch_gtk_dialog`). Unity may simply be gone, and the user is there;
     3. not present, or the read failed after a timeout or NoReply: an unattended cancel, reason "the shell's
        end-session dialog did not answer and the session is no longer in front".
   - A Cinnamon or Gtk dialog already shown keeps today's path (DC round 3, note 7).
4. **The last-client exit** (:2702-2706, :3086-3091) with a reboot or shutdown type while not SETTLED asks the gate.
   Anything other than "yes" makes `logout_type` LOGOUT. There is nobody left to cancel to.

**The shell's dialog vanishing** (round 4, finding 5):
- The manager watches the name owner of `shell_dialog_proxy` (`notify::g-name-owner`).
- If the owner goes away while `shell_dialog_open` is set and the phase is QUERY_END_SESSION:
  - clear `shell_dialog_open`;
  - in ABSENT, an unattended cancel, reason "the shell's end-session dialog went away";
  - in SETTLED, the same cancel, because the user can ask again. Today's code waits for good there.

**The shell's own Canceled while not SETTLED** (round 4, finding 4): Unity's lock cancels its pending request. That
is the user's lock, so it stays a cancel. `on_shell_dialog_signal` adds a `g_message` with the action and the
requester.

**`cancel_end_session_unattended (manager, reason)`** works as in round 4:
- a `g_warning` with the action, reason, requester and blockers (logout inhibitors with app id and reason, and the
  silent clients as "not responding");
- then `cancel_end_session`, which since +unity10 clears the shell flags, sends Close, removes the JIT inhibitors,
  tells the clients and resets mode, type and `dialog_action`;
- the terminating latch of part 1 still wins.

**The gate** (round 4, finding 6):
- `csm_system_can_restart_unattended` / `csm_system_can_stop_unattended`.
- csm-systemd calls CanReboot/CanPowerOff with a 5000 ms timeout. Only "yes" passes, and a NULL `sd_proxy`, an
  error or a timeout gives FALSE.
- ConsoleKit calls ConsoleKit2's `CanReboot`/`CanPowerOff` and passes only "yes". An error, for example an old
  ConsoleKit without the method, gives FALSE. It never falls back to the lenient `can_*`
  (csm-consolekit.c:632, :669).
- **csm's own logind inhibitor.** csm holds a `sleep:shutdown` lock while a SUSPEND-flag app inhibitor exists
  (csm-systemd.c:965-997). It is taken in "block-weak" mode, which logind does not honour for the user who owns it
  (org.freedesktop.login1(5), "block-weak", systemd 257 and later). So the gate should get the answer EXIT would get.
  - This is **measured before any code (M1).** A process of mike outside any session is started by a root timer, as
    in logs/20. Switched away, it calls CanPowerOff and CanReboot with and without an app inhibitor that makes csm
    take its lock. The same is done in the foreground.
  - If the lock changes the answer, the design comes back to the Challenger before code.

**Requester** (round 4, finding 8):
- recorded after the NotInRunning and lockdown checks (:2322-2337 and the same in each entry point), so a refused
  second request does not overwrite it;
- the D-Bus sender name at once, the pid and comm through an asynchronous `GetConnectionUnixProcessID`, filled in
  when the reply arrives; an XSMP logout-request's client id and app name;
- cleared on the return to RUNNING.

**Re-entry, not changed, and the remaining gap:** the same as round 4. The gap is that the gate's answer can change
before EXIT.

## Which request takes which path (round 4, finding 3)

| request | how it reaches csm | in an ABSENT session |
|---|---|---|
| `org.gnome.SessionManager.RequestShutdown` / `RequestReboot` (external) | `request_*` directly (:2481, :2505), no dialog wanted | with light-locker compiz is silent: grace, then the silent branch and the gate. With Unity's lock compiz answers: no grace, the gate at once |
| Unity's own Shutdown/Reboot/Logout (`com.canonical.Unity.Session.Shutdown` etc.) | csm `Shutdown`/`Reboot`/`Logout` → `show_*_dialog` → `shell_dialog_wanted` (:4489-4503, :4516-4526) | grace with light-locker, then the dialog branch: cancelled whatever logind says |
| `org.gnome.SessionManager.Logout(1)` | `request_logout(NO_CONFIRMATION)` | as +unity8/+unity9: grace, then the silent logout |
| `com.canonical.Unity.Session.RequestShutdown` etc. | never reaches csm (SessionDBusManager.cpp:144-146): Unity shows its own dialog | not changed by this design. Unity's dialog is still up on return; this is a Unity-side leftover for a backlog task |
| u-s-d's power key, `interactive` | csm `Shutdown`, but not on the lock screen (gsd-media-keys-manager.c:2229-2231) | measured in T12 |

## Expected behaviour

| case | +unity11 | +unity12 |
|---|---|---|
| light-locker, switched away, external RequestShutdown, logind "challenge" | Open times out, stale Gtk and Unity dialogs | grace 30 s, then cancelled; the warning names the requester and "challenge"; nothing on return |
| the same, logind "yes" (another active session) | the same | grace, then powers off |
| light-locker, switched away, Unity's own Shutdown or a NORMAL logout | Open times out, stale dialogs | grace, then cancelled |
| Unity's lock, any request needing a dialog | the dialog over the lock (round-2 finding 6) | cancelled at once (compiz answers, no grace) |
| an app inhibitor or a late refusal, switched away | stale dialogs | grace; the request goes on if the blocker is gone, otherwise it is cancelled |
| back during the grace | — | 3 s after the return: the normal outcome (dialog, or the silent end) |
| request 0.5-2 s after an unlock | normal | deferred until settled, then normal |
| dialog opened in the foreground, then light-locker switches away | waits; a late reply can end or cancel | waits; re-decided 3 s after the return |
| dialog opened in the foreground, then Unity's lock | Unity cancels it itself | the same, now logged with the requester |
| Unity restarts while its dialog is open | QUERY for good, later requests NotInRunning | cancelled, logged |
| foreground, settled | unchanged | unchanged |

## Tests (target2, a +unity12 build over the live stack)

Rules for every test:
- The session manager is at least 60 s old.
- External requests come from a root timer running the call in mike's user bus, without a logind session (logs/20).
  `list-sessions` and `show-user mike -p State` are recorded at gate time.
- The two lockers are told apart: light-locker, or Unity's lock with light-locker not running (`pkill -x`, checked
  with `pgrep -x`).
- The decision points are traced with bpftrace uprobes on the +unity12 dbgsym: `query_end_session_complete`,
  `query_reevaluate`, `open_shell_dialog` and its return, `launch_gtk_dialog`, `cancel_end_session_unattended`,
  `end_phase`. They are traced alongside logind's PropertiesChanged (dbus-monitor --system).

| # | test |
|---|---|
| M1 | before code: CanPowerOff/CanReboot as mike outside a session, switched away and in the foreground, with and without csm's own inhibitor (see the gate) |
| T1 | light-locker, switched away, external RequestShutdown, then RequestReboot, no other mike session: cancelled after the grace; the warning says "challenge" and names the requester; the guest stays up; on return no dialog, no `cinnamon-session-quit`, Unity holds no request; then a foreground logout works |
| T1b | the same with Unity's own `com.canonical.Unity.Session.Shutdown`: cancelled through the dialog branch, whatever logind says |
| T2 | T1 with mike's ssh session open (logind "yes"): powers off; a second run reboots (cold cycles) |
| T3 | an app inhibitor, switched away, NORMAL logout: cancelled after the grace; the warning names the inhibitor; nothing on return; the next logout works |
| T4 | a refusing D-Bus client and a held XSMP interaction (the card's dbus-refuse.py and xsmp-refuse.c): as T3, the warning names the client |
| T5 | with Unity's lock (light-locker leaves LockedHint yes and would not exercise the settle rule): switched away, a request, then `loginctl activate` so Unity's lock comes up about 1.2 s later; the trace shows compiz's reply landing in that window (UNSETTLED), the decision deferred, and no Open; then cancelled as ABSENT (locked) |
| T6 | back during the grace and unlocked: the normal dialog within 3-4 s of the unlock (trace times). Back and Unity-locked: cancelled, nothing over the lock |
| T7a | light-locker: a dialog opened in the foreground with an app inhibitor, switched away, the inhibitor released: no end and no cancel; on return the dialog is there, and 3 s later NORMAL waits for the answer while `NO_CONFIRMATION` ends |
| T7b | the same with Unity's lock: Unity cancels its request; the journal names it |
| T8 | a suspend-only inhibitor (so csm holds its lock) and a switched-away external RequestShutdown: the gate's answer matches M1 |
| T9 | the last-client exit during the grace with a reboot type: the remaining clients' user units are stopped with `systemctl --user stop`. If the clients cannot all be stopped that way on target2, the branch is covered by review only, and that is recorded |
| T10 | regressions: -014's switched-away Logout(1); EA (only compiz silent); part 1's SIGTERM during the grace; -003's away scenario; foreground NORMAL logout, reboot dialog cancel, Logout(1) |
| T11 | after each cancel, no SaveYourself ping-pong with compiz for 60 s |
| T12 | the power key (`xdotool key XF86PowerOff`) with Unity's lock up and with the session unlocked, on +unity11 and +unity12: record what reaches csm and what the user sees |
| T13 | a request 0.5-2 s after an unlock: the normal dialog within about 3 s, no cancel |
| T14 | switch to the greeter while Open is in flight (request and `dm-tool switch-to-greeter` together, repeated): for any run where the trace shows the switch inside Open, no `launch_gtk_dialog` and a logged cancel. If no run overlaps, that is recorded and the branch rests on review |
| T15 | Unity restarted (`unity --replace` from mike's session) while its dialog is open: the request is cancelled and logged, and a later logout works |

## Questions for the Challenger (round 5)

1. Is cancelling in SETTLED when the shell's name owner vanishes right, or should a SETTLED session fall back to the Gtk
   dialog there?
2. Is M1 enough for the inhibitor question, or should the gate drop csm's own lock before asking regardless?
3. Is any decision point missing from patch B's list?

## Round 4's answers kept

Round 4's questions were answered in dc-round4.md: a timed settle, waiting under rule 1 with re-evaluation and the
escape, and ConsoleKit2's strict Can*.
