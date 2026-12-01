# cinnamon-session +unity9, part 1: END_SESSION and silent clients, and forced ends in the query phase

Agent B, 2026-12-01. **Round 4 of the shared design**, part 1 only, for the Design Challenger. No code yet.

C split the work on 2026-12-01:
- **Part 1 (this design, +unity9, UNITY-20261129-001):**
  - EA: END_SESSION does not wait for clients the existing +unity8 grace already dropped.
  - The forced end: SIGTERM and logind's SessionRemoved in any phase of the end of the session.
- **Part 2 (+unity10, UNITY-20261017-003):**
  - 1A: the grace for every non-forced request;
  - 2B: the clean cancel;
  - the strict logind gate;
  - "settled present";
  - the `shell_dialog_open` rule;
  - requester logging.

  Part 2's facts and the DC's round 1-3 findings are in `../UNITY-20261017-003-csm-inactive-cases/` (DESIGN.md round 3,
  dc-round1-3.md) and carry over to it.

**Part 1 does not change today's behaviour for non-forced requests in an inactive session.**
- RequestShutdown/RequestReboot, an app inhibitor, or a refusing client while switched away are still dropped about
  26 s after reaching the dialog path, with stale dialogs. That is UNITY-20261017-003's measured +unity8 behaviour
  (logs/02-07).
- The +unity8 grace stays keyed on `logout_mode == NO_CONFIRMATION` (Logout(1)).
- Fixing that is part 2. Nothing in part 1 depends on 2B, and nothing in it pre-empts 2B.

Line numbers refer to the patched 6.4.2-1+unity8 tree.

## Facts

1. **A switched-away Logout(1) takes about 62 s** (UNITY-20261013-009 logs/16; UNITY-20261017-003 logs/04).
   - The +unity8 grace waits 30 s for compiz, which is AIGLX-suspended and silent (UNITY-20261017-002).
   - END_SESSION then sends compiz its SaveYourself again and waits its full 30 s phase timeout
     (`CSM_MANAGER_PHASE_TIMEOUT`, `do_phase_end_session`, :869-901).
   - For XSMP, that second SaveYourself is only queued while the first is unanswered (`csm-xsmp-client.c`:419-423).
2. **cinnamon-session runs in `user@1000.service/app.slice/unity-session.service`, not in the logind session scope**
   (UNITY-20261017-003 logs/13, M3).
   - logind's session teardown (`loginctl terminate-session`, the session ending for another reason) therefore does
     not send it SIGTERM.
   - Its only notice is logind's `SessionRemoved` (`csm-systemd.c`:569-585). Today that handler logs and drops the
     proxy, and nothing else happens.
   - SIGTERM reaches it only when systemd stops `unity-session.service` (`KillMode=control-group`, 90 s stop timeout)
     or user@1000.
3. **SIGTERM outside RUNNING is ignored today.**
   - main.c's `term_or_int_signal_cb` calls `csm_manager_logout (FORCE)`. That returns NotInRunning outside RUNNING
     (:3215-3220) and LockedDown under lockdown (:3222-3228).
   - The handler returns FALSE, so the signal source is removed and a second SIGTERM is not handled either.
4. **Paths that can undo a forced end** (DC round 3, finding 3):
   - `on_shell_dialog_signal` (:4176-4210): a late Confirmed* sets a reboot/shutdown `logout_type` and calls
     `do_inhibit_dialog_action` → FORCE → `end_phase`. A late Canceled calls `cancel_end_session`.
   - An XSMP `InteractDone(cancel)` reaches `cancel_end_session` through `_handle_client_end_session_response`
     (:3115-3117).
   - `cancel_end_session` is guarded only by `phase < QUERY_END_SESSION` (:1081), so it returns END_SESSION to RUNNING.
   - The dialog interface's Restart/Shutdown/Logout (:2716-2733) call `request_*`, which overwrite `logout_type` and
     call `end_phase`.
   - `csm_manager_quit` (:495-525) calls logind Reboot/PowerOff for the reboot/shutdown types.

## Design

Two patches.

### Patch A: END_SESSION does not wait for clients already silent (EA)

- **State.** `silent_clients`, a GSList of client ids (strdup'ed; ids are never reused).
- **Filled** in `_on_query_end_session_timeout`. When the grace has run out with the session still inactive, each
  remaining query client takes the `! active` branch of the loop (:1442-1444) and is dropped; its id is added there.
- **An id is removed**:
  - in `_handle_client_end_session_response`, because the client answered (DC round 1, finding 5a);
  - in `on_store_client_removed` (:3312), because the client is gone.
- **The list is cleared** in `do_phase_query_end_session` and `cancel_end_session`. It is not cleared on activation
  (DC round 2, finding 11).
- **`_client_end_session` (:839).** The message is still sent: EndSession for D-Bus clients, the queued SaveYourself
  for XSMP. If the client's id is on the list **and the session is still inactive**
  (`csm_system_is_active () == FALSE`), it is not added to `query_clients`. A user who has come back gets today's
  wait.
- **After the foreach in `do_phase_end_session`** (:895-900): if `query_clients == NULL`, call `end_phase`, so the
  phase does not wait 30 s for nobody (DC round 1, finding 5b). `end_phase` clears `phase_timeout_id` (:549-552).
  Part 2 of END_SESSION cannot be pending at that point, because `next_query_clients` is filled only by END_SESSION
  answers (:3164-3172).
- **An ordinary slow client is not affected**: it answered in the query phase, so it was never on the list.
  `xsmp-slow.c` answering after the grace (-014 round 2) is removed from the list by its answer, so its END_SESSION
  save is waited for.
- **Expected:** a switched-away Logout(1) goes from about 62 s to about 32 s.

### Patch B: SIGTERM and SessionRemoved end the session as a logout, in any phase (the forced end)

**Entry.** A new exported `csm_manager_terminate (CsmManager *manager)`:
- main.c's `term_or_int_signal_cb` calls it instead of `csm_manager_logout (FORCE)`;
- it is also connected to a new `session-removed` signal.

The signal is installed in `csm_system_default_init` (`csm-system.c`:41-77), with no arguments, and emitted by
csm-systemd's existing `SessionRemoved` handler for our own session (:569-585). ConsoleKit compiles and never emits
it (DC round 3, finding 13).

**Behaviour.** It sets a `terminating` latch (once set, it stays set), then by phase:

| phase | what `csm_manager_terminate` does |
|---|---|
| RUNNING | `request_logout (FORCE)` directly. This bypasses `_log_out_is_locked_down`, because a session being removed or stopped cannot be kept alive by a lockdown setting (DC round 3, finding 9). It does not go through `user_logout`'s prompt. |
| QUERY_END_SESSION (any sub-state: the grace, a pending Open, an open shell dialog) | `logout_mode = FORCE`, `logout_type = LOGOUT`, `shell_dialog_open = FALSE`, `shell_dialog_wanted = FALSE`, `dialog_action = UNDEFINED`, then `end_phase`. END_SESSION then runs with the FORCEFUL flag. |
| END_SESSION | the same settings, then `end_phase`, so it does not wait out the phase. |
| EXIT and later | `logout_type = LOGOUT` if `quit_requested` is still FALSE; otherwise nothing, because the request was already made. |

A synchronous Open in flight finishes first: the signal source runs from the main loop after it returns (DC round 3,
answer to question 3).

**The latch** makes these no-ops once it is set (DC round 3, finding 3):
- `cancel_end_session` (an early return): no late Canceled and no XSMP `InteractDone(cancel)` returns the session to
  RUNNING;
- `on_shell_dialog_signal`: no late Confirmed* turns the logout into a shutdown or reboot;
- `do_inhibit_dialog_action`;
- the dialog interface's Restart/Shutdown/Logout/Cancel: the invocation is completed and nothing is done;
- `csm_manager_quit` therefore sees `logout_type = LOGOUT` and calls `csm_quit()` (:501-502), with no logind call. **A
  session ended from outside never becomes a poweroff or reboot of the machine.**

**Why it is safe for the forced paths C named.**
- The active user's poweroff while this session is in the background reaches us as SessionRemoved or as systemd's
  SIGTERM (user@1000 being stopped). Either way the session now ends at once as a logout, instead of waiting for
  SIGKILL after 90 s.
- A logind-initiated shutdown does not need this session to request anything.

**SessionRemoved while RUNNING** forces a logout. The session is gone, and the handler already checks that the removed
session is ours (DC round 3, finding 9: acceptable).

## Not changed in part 1 (explicitly)

- The +unity8 grace condition (Logout(1) only), and with it the about-26 s drop of every other inactive-session
  request, with stale dialogs (part 2).
- `end_session_or_report_inhibitors` and `launch_gtk_dialog`.
- The foreground: with the session active, patch A does not apply, and patch B only changes what happens on SIGTERM or
  session removal.
- The lock-screen power menu: indicator-session confirms through Unity's dialog and calls logind PowerOff directly
  (`indicator-session` `src/backend-dbus/actions.c`:629-640, 829-858). That path never touches cinnamon-session; it is
  measured for part 2.

## Tests (target2, +unity9 build)

**Regressions:**
- -014's switched-away Logout(1);
- -014 round 2's `xsmp-slow.c`;
- -009/-010 (once per client, watch id);
- a foreground logout, and one with at-spi2-registryd stopped;
- the round-1 inactive cases (UNITY-20261017-003 logs/02-07): unchanged, still dropped after about 26 s (proves part 1
  does not touch them).

**New:**

| # | test |
|---|---|
| P1 | switched-away Logout(1), compiz silent: the session ends in about 32 s; END_SESSION ends right after the grace (no 30 s wait) |
| P2 | `xsmp-slow.c` answering after the grace while switched away: its END_SESSION save is waited for and completed |
| P3 | the session made active again during END_SESSION (after the grace): today's wait applies |
| P4 | SIGTERM to cinnamon-session only (`systemctl --user kill --kill-whom=main -s TERM unity-session.service`; MainPID = cinnamon-session checked) in RUNNING, with lockdown `disable-log-out=true`: the session ends as a logout |
| P5 | the same SIGTERM during the query grace of a switched-away RequestShutdown: the session ends at once as a logout; the guest stays up |
| P6 | `loginctl terminate-session` during that grace: the journal shows "was removed" followed by the terminate action; the session ends as a logout; the guest stays up |
| P7 | the latch: a foreground Logout with an app inhibitor (Unity's dialog open), SIGTERM to main, then the dialog's Shut Down confirmed with the keyboard: the session ends as a logout, no logind PowerOff (journal), the guest stays up |
| P8 | an XSMP client holding an interaction, then SIGTERM, then the client sends `InteractDone(cancel=True)`: the session still ends (no return to RUNNING) |

## Questions for the Challenger

1. Is the latch complete: any other path from END_SESSION/EXIT back to RUNNING, or to a reboot/shutdown
   `logout_type`, once it is set?
2. In EXIT with `quit_requested` already TRUE for a reboot/shutdown (a confirmed shutdown in progress), SIGTERM does
   nothing. Agreed, given that the request was already made?
3. EA keys on `csm_system_is_active` (logind Active only). Part 2 will move it to "settled present". Is plain Active
   safe enough for part 1, given that a user who has come back only gets today's wait?
