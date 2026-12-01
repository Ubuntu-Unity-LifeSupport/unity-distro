# cinnamon-session +unity9, part 1: END_SESSION and silent clients, and forced ends in the query phase

Agent B, 2026-12-01. **Round 5 of the shared design**, part 1 only, for the Design Challenger. Round 4 (the first on
part 1) was REVISE (dc-round4.md); its findings are answered inline, marked with their numbers. No code yet.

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
   - The handler returns FALSE, so the signal source is removed and GLib restores SIG_DFL: a second SIGTERM kills the
     process at once.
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

Two patches. The changes since round 4 (dc-round4.md) are marked with the finding numbers.

### Patch A: END_SESSION does not wait for clients already silent (EA)

**State.** `silent_clients`, a GSList of client ids (strdup'ed; ids are never reused).

**The list is filled:**
- in `_on_query_end_session_timeout`: when the grace has run out with the session still inactive, each remaining
  query client takes the `! active` branch of the loop (:1442-1444) and is dropped; its id is added there;
- by patch B's terminate in QUERY_END_SESSION: every client still in `query_clients` is added (round 4, #2).

**An id is removed:**
- in `_handle_client_end_session_response` (the client answered);
- in `on_store_client_removed` (:3312, the client is gone).

This matters only while QUERY_END_SESSION is still held after the drop: an app inhibitor's dialog path, where the
user may come back and confirm. When the grace runs out inactive and nothing else blocks, the path to END_SESSION runs
in the same tick (:1474 → :1314-1317 → `end_phase` → `do_phase_end_session`), so a later answer cannot come before it
(round 4, #5).

**The list is cleared** in `do_phase_query_end_session` and `cancel_end_session`. It is not cleared on activation.

**`_client_end_session` (:839).** The message is still sent: EndSession for D-Bus clients, the queued SaveYourself
for XSMP. The client is not added to `query_clients`, and is counted as skipped, when its id is on the list and
either:
- the session is inactive (`csm_system_is_active () == FALSE`, read once at the foreach), or
- `terminating` is set (patch B; round 4, #2).

**After the foreach in `do_phase_end_session`** (:895-900): if at least one client was skipped as silent and
`query_clients == NULL`, call `end_phase`.
- Without a skipped client (every `csm_client_end_session` failed, :847-851), today's 30 s wait is kept (round 4, #6).
- `end_phase` clears `phase_timeout_id` (:549-552).
- Part 2 of END_SESSION cannot be pending there, because `next_query_clients` is filled only by END_SESSION answers.

**Accepted trade-off** (round 4, #5): a client that answers only *after* the grace, while switched away, is not
waited for in END_SESSION. If compiz is skipped too, the session goes to EXIT and such a client gets Stop/Die
(`_client_stop`, :956-963) without its END_SESSION save. That is the same client that did not answer within 31 s.
A client answering *inside* the grace is unaffected: -014 round 2's `xsmp-slow.c` answered 3 s late (UNITY-20261013-009
README) and still completes its save.

**Expected:** a switched-away Logout(1) goes from about 62 s to about 32 s.

### Patch B: SIGTERM and SessionRemoved end the session as a logout (the forced end)

**Entry.** A new exported `csm_manager_terminate (CsmManager *manager)`:
- main.c's `term_or_int_signal_cb` calls it instead of `csm_manager_logout (FORCE)`. The handler still returns FALSE;
  GLib then restores SIG_DFL, so a second SIGTERM kills the process, which is an acceptable escalation (round 4, #11);
- it is also connected to a new `session-removed` signal.

The signal is installed in `csm_system_default_init` (`csm-system.c`:41-77), with no arguments. csm-systemd's
existing `SessionRemoved` handler for our own session (:569-585) emits it as its **last statement**, after the proxy
cleanup (round 4, #10). ConsoleKit is always compiled (meson.build:34) and never emits it.

**Once only** (round 4, #3). If `terminating` is already set, `csm_manager_terminate` returns at once. SessionRemoved
followed by SIGTERM (user@1000 stopping after its last session), or SIGTERM followed by SessionRemoved (Cinnamon in
the session scope), act once.

**Otherwise** it sets `terminating`, then by phase:

| phase | what `csm_manager_terminate` does |
|---|---|
| before RUNNING (STARTUP … APPLICATION) | `csm_quit ()`: a session stopped or removed while starting does not go on starting (round 4, #4) |
| RUNNING | clear `shell_dialog_wanted`, `shell_dialog_open` and `dialog_action` (round 4, #7), then `request_logout (FORCE)` directly: no `user_logout` prompt and no lockdown check there. `end_phase`'s own lockdown check in RUNNING (:565-569) is skipped when `terminating` is set (round 4, #1), so a lockdown setting cannot keep a removed or stopped session alive, and the phase does leave RUNNING |
| QUERY_END_SESSION (any sub-state: the grace, a pending Open, an open shell dialog) | `logout_mode = FORCE`, `logout_type = LOGOUT`, clear the three dialog fields, remove `query_timeout_id`, move every id in `query_clients` onto `silent_clients` (round 4, #2), then `end_phase`. END_SESSION then waits only for clients that did answer the query, with the FORCEFUL flag |
| END_SESSION | `logout_mode = FORCE`, `logout_type = LOGOUT`, clear the three dialog fields. **No `end_phase`:** the phase timeout (30 s, within systemd's 90 s stop timeout) is kept, so clients saving now are not cut off (round 4, #3) |
| EXIT, with a reboot/shutdown request still waiting for logind (the `shutdown-prepared` handler connected and not yet run) | `csm_quit ()`. The request is with logind already, and the delay inhibitor's fd closes on exit. Otherwise cinnamon-session could linger with no SIGTERM ever coming (fact 2; round 4, #9) |
| EXIT otherwise | nothing (`csm_manager_quit` has already run: `do_phase_exit` → `end_phase` → `csm_manager_quit`, :956-963, :494-496) |

A synchronous Open in flight finishes first: the signal source runs from the main loop after it returns.

**The latch.** Once `terminating` is set, these are no-ops:
- `cancel_end_session`: an early return before anything else, so no late Canceled, D-Bus cancel or XSMP
  `InteractDone(cancel)` returns the session to RUNNING. This includes EXIT, where :1081 would not stop it;
- `on_shell_dialog_signal`;
- `do_inhibit_dialog_action`: the latch check comes **first**, before the switch, so the dialog interface's
  IgnoreInhibitors after terminate (`dialog_action` is UNDEFINED) cannot reach `g_assert_not_reached` (:1288; round 4,
  #8);
- all the dialog interface methods (:2706-2744), including Suspend, Hibernate and SwitchUser (round 4, #8). The
  invocation is completed and nothing is done;
- `launch_gtk_dialog`: no Gtk dialog is spawned once terminating (round 4, #7).

So `csm_manager_quit` sees `logout_type = LOGOUT` and calls `csm_quit()` (:501-502), with no logind call. **A session
ended from outside never becomes a poweroff or reboot of the machine.**

Once the phase has left RUNNING, the D-Bus Logout/Shutdown/Reboot/RequestShutdown/RequestReboot methods, `user_logout`
and the XSMP logout request are already refused. With finding 1 fixed, terminate always leaves RUNNING.

**Cinnamon (non-Unity) sessions** change too (round 4, #12):
- SIGTERM now ends them even under lockdown;
- both SIGTERM and SessionRemoved can arrive, and the second is a no-op.

**Inhibitors** (round 4, #12):
- the block-weak and delay inhibitor code (csm-systemd.c) is not touched; the delay inhibitor is taken only in
  `attempt_*`;
- the block-weak lock is held until exit, at most the END_SESSION wait.

**Note for part 2:** 2B's changes to `cancel_end_session` must sit after the latch's early return.

## Not changed in part 1 (explicitly)

- The +unity8 grace condition (Logout(1) only), and with it the about-26 s drop of every other inactive-session
  request, with stale dialogs (part 2).
- `end_session_or_report_inhibitors`, and `launch_gtk_dialog` except its latch check.
- The foreground: with the session active, patch A does not apply, and patch B only changes what happens on SIGTERM or
  session removal.
- The lock-screen power menu: indicator-session confirms through Unity's dialog and calls logind PowerOff directly
  (indicator-session `src/backend-dbus/actions.c`:629-640, 829-858). That path never touches cinnamon-session, and it
  is measured for part 2.

## Tests (target2, +unity9 build)

**Regressions:**
- -014's switched-away Logout(1);
- -014 round 2's `xsmp-slow.c` answering inside the grace (3 s late): its save completes;
- -009/-010 (once per client, watch id);
- a foreground logout, and one with at-spi2-registryd stopped;
- the round-1 inactive cases (UNITY-20261017-003 logs/02-07): unchanged, still dropped after about 26 s.

**New:**

| # | test |
|---|---|
| P1 | switched-away Logout(1), compiz silent: the session ends in about 32 s; END_SESSION ends right after the grace (no 30 s wait) |
| P2 | `xsmp-slow.c` answering after the grace (DELAY 35 s) while switched away: as accepted, not waited for; the session ends in about 32 s and the client gets Die (its log) |
| P3 | switched-away Logout(1) with an app inhibitor held: the grace drops compiz and QUERY stays (dialog path); the user returns before the 26 s drop and confirms in Unity's dialog: END_SESSION waits for compiz, which answers now (today's wait) |
| P4 | SIGTERM to cinnamon-session only (`systemctl --user kill --kill-whom=main -s TERM unity-session.service`, with MainPID = cinnamon-session checked) in RUNNING, with lockdown `disable-log-out=true`: the session ends as a logout |
| P5 | the same SIGTERM during the query grace of a switched-away Logout(1) with an app inhibitor: the session ends as a logout without END_SESSION waiting for compiz (about 0-2 s, journal) |
| P6 | `loginctl terminate-session` during that grace: the journal shows "was removed", then the terminate action, **before** X clients go away; the session ends as a logout; the guest stays up |
| P7 | the latch, proved directly: a foreground Logout with an app inhibitor (Unity's dialog open), SIGTERM to main, then over D-Bus the dialog interface's IgnoreInhibitors, Cancel and Restart: no assert, no return to RUNNING, no logind call from cinnamon-session (journal), the session ends as a logout, the guest stays up |
| P8 | an XSMP client holding an interaction, then SIGTERM, then the client sends `InteractDone(cancel=True)`: the session still ends (no return to RUNNING) |
| P9 | SIGTERM, then `loginctl terminate-session` (and the other order): one terminate action in the journal, the second a no-op |
| P10 | SIGTERM during a foreground logout's END_SESSION with an XSMP client still saving (`xsmp-slow` answering END_SESSION late): its save completes within the phase timeout |
| P11 | a confirmed foreground reboot whose logind call waits (a root-held block inhibitor, as in logs/02), then `loginctl terminate-session`: cinnamon-session exits (`csm_quit`); the guest does not reboot |
| P12 | a Cinnamon (non-Unity) session smoke test, if a Cinnamon session can be started on target2 without new packages; otherwise noted as untested |

## Questions for the Challenger (round 5)

1. With the round-4 findings addressed, is the latch complete?
2. EXIT with a pending logind request: `csm_quit()` on terminate. Agreed?
3. Is the trade-off in patch A (a client answering only after the grace is not waited for) acceptable as stated?

## Round 5: APPROVE (dc-round5.md), with conditions folded in here before code

- **C1 (round-5 finding 1).** While `terminating`, `_on_query_end_session_timeout` reads `active` even under FORCE.
  Each client it drops while `terminating && ! active` goes onto `silent_clients`. A RUNNING terminate in a
  switched-away session therefore does not wait 30 s for compiz in END_SESSION. Test P13: SIGTERM to main in RUNNING
  while switched away, with X surviving; the session ends without the 30 s wait.
- **C2 (finding 2).** P7, P8 and P9 keep END_SESSION open with a client that answers late: `xsmp-slow` delaying its
  END_SESSION answer by about 20 s, and not using X, so that it survives `terminate-session`. Before each step the test
  checks that `org.gnome.SessionManager` is still owned and that `IsSessionRunning` is false. Afterwards, no
  "Cancelling the end of session" in the journal.
- **C3 (finding 3).** P11 runs only if its precondition holds: cinnamon-session alive, "Attempting to restart using
  systemd" logged with no "Unable to shutdown/restart", and the polkit prompt on screen (screenshot). Otherwise the
  EXIT row is recorded as untested. Whether the guest reboots is decided by logind and polkit, not by cinnamon-session.
- **C4 (findings 4, 5).**
  - In EXIT, terminate calls `csm_quit()` unconditionally. It is idempotent: the LOGOUT type has already called it,
    and a reboot/shutdown's only pending work is `on_shutdown_prepared`, which calls `csm_quit` too.
  - A request logind has already accepted (waiting for PrepareForShutdown) still reboots or powers off. The claim is
    narrowed to: **cinnamon-session itself never asks logind to power off or reboot after a terminate.**
  - Unity's dialog left on screen after a QUERY terminate is not closed: cinnamon-session has no Close for it,
    `close_end_session_dialog` covers Cinnamon/Gtk only. After cinnamon-session exits, a click there makes Unity fall
    back to logind itself. That is Unity's path, recorded with UNITY-20261201-006.
- **C5 (findings 6, 7, 9).**
  - `active` is read with `g_object_get (system, "active", …)` as the grace does; there is no `csm_system_is_active`.
  - The new fields of `ClientEndSessionData` are initialised in `do_phase_end_session_part_2` too.
  - The latch covers the dialog methods at :2706-2744 plus IgnoreInhibitors, not GetCapabilities.
  - Before RUNNING, the phase is set to EXIT before `csm_quit()`, as `on_name_lost` does.
  - The silent list's purpose in a held QUERY is corrected: it makes a terminate after the drop skip compiz, and
    compiz's own answer removes its id and restores the wait.
  - csm-systemd logs at warning level which source chose our session (own process, `XDG_SESSION_ID`, or
    `User.Display`), and P6 checks it.
- **Also.** P4 resets `disable-log-out` in teardown. P3 records whether the logout was confirmed by the user or by
  Unity's repeated-Open auto-confirm (round-5 finding 8, an existing bug: UNITY-20261201-007, backlog).
