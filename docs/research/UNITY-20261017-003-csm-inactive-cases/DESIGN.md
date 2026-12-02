# UNITY-20261017-003 + UNITY-20261129-001: end-session requests in an inactive session (cinnamon-session +unity9)

Agent B. **Round 3**, 2026-12-01: REVISE (dc-round3.md). **Since then, C split the work:** EA and the forced end (patches 3 and 4 below) moved to part 1, cinnamon-session +unity9 under UNITY-20261129-001 (`../UNITY-20261129-001-csm-end-session-silent-client/DESIGN.md`). This design is now part 2 (+unity10): 1A, 2B, the strict logind gate, settled presence, the shell_dialog_open rule and requester logging. DC round 3's findings 1-2 and its notes are open for it, and its finding 3 is answered in part 1. The rest of the text is round 3 as reviewed. Round 1 was REVISE (dc-round1.md), round 2 was REVISE (dc-round2.md); the table at the end maps round 2's findings to their answers. No code yet. C approved bundling both tasks into one design and one +unity9 build. Line numbers refer to the patched 6.4.2-1+unity8 tree.

## Facts

From round 1, re-checked by the DC:

1. **+unity8's grace covers only Logout(1).** It is keyed on `logout_mode == NO_CONFIRMATION` (:1415).
   `request_reboot()`/`request_shutdown()` (:3858) do not set `logout_mode`.
2. **An inhibited request in an inactive session is cancelled about 26 s after it reaches the dialog path, without
   anyone being told.**
   - The path: `open_shell_dialog` times out after 25 s (compiz is AIGLX-suspended), then `launch_gtk_dialog` finds
     the phase still in QUERY_END_SESSION and calls `cancel_end_session` (:4061-4064).
   - On return, stale dialogs are waiting (logs/02-07).
3. **XSMP's refusals.** `SaveYourselfDone(False)` is an ordinary answer, with is_ok TRUE (:1253, the same as
   gnome-session 40.8 and as the XSMP specification allows). A refusal is a held InteractRequest (:1198). The D-Bus
   refusal is `EndSessionResponse(false)`.
4. **The foreground works as designed** (logs/08).
5. **Removing an inhibitor does not advance the phase** (:3494). But every late reply or disconnect in
   QUERY_END_SESSION calls `query_end_session_complete` again, because `query_clients` is NULL after the grace
   (:3160-3162, :2453-2466). That call re-runs `end_session_or_report_inhibitors`.
6. **On Unity, NORMAL reaches the query phase before any confirmation.** `show_end_session_dialog` sets
   `shell_dialog_wanted` and calls `request_*` (:4295-4305). The confirmation is the shell dialog that
   `end_session_or_report_inhibitors` opens (:1343). (This corrects round 1.)
7. **For XSMP, END_SESSION's SaveYourself is only queued while the query SaveYourself is unanswered**
   (`csm-xsmp-client.c`:419-423). D-Bus clients do get EndSession.

New, measured 2026-12-01 (logs/12-15). The stack was the published one: cinnamon-session +unity8, light-locker +unity5,
u-s-d +unity16, unity +unity14, systemd 259.9-0ubuntu0.1, polkitd 127-2ubuntu1.1.

8. **cinnamon-session does not run in the logind session.** Its cgroup is
   `user@1000.service/app.slice/unity-session.service`, not `session-3.scope` (logs/13, M3).
   - So `loginctl terminate-session` and logind's session teardown do not send it SIGTERM.
   - logind's `SessionRemoved` (`csm-systemd.c`:569-585, our "Handle a missing or removed logind session" patch) is
     the only notice it gets. Today that handler logs and drops the proxy; `active` keeps its last value.
   - `unity-session.service` has `KillMode=control-group` and `TimeoutStopUSec=1min 30s`.
9. **logind does not power off or reboot for an inactive session without asking.** pkcheck was run against
   cinnamon-session's own pid, with `org.freedesktop.login1.power-off`/`reboot`.
   - **The decisive run** (logs/20): a root systemd timer, with the ssh session closed before it fired, so mike had only
     his graphical session (and his user manager).
     - mike's session in front: user State `active`, authorized (rc 0).
     - Switched to the greeter: user State `online`, **challenge (rc 2)**.
     - Activated again: rc 0.
   - The round-2 "yes" for mike (logs/13, 17) was the test harness: mike's own ssh session, which is seatless and
     active, made the user `active` for polkit (DC round 2, finding 3). utest's inactive tty (rc 2) and mike's remote
     ssh (rc 2) fit the same rule.
   - **In real use, a switched-away no-prompt reboot or shutdown is therefore not authorized for anyone**, admin or
     not, unless the user has another active session.
   - If cinnamon-session went on to END_SESSION anyway, `csm_manager_quit` would call PowerOff/Reboot, logind would
     refuse, and `on_shutdown_prepared(FALSE)` would `csm_quit()` (`csm-manager.c`:473-483): logged out, machine
     still up (DC round 1, finding 1).
   - `csm_system_can_stop/can_restart` count "challenge" as yes (`csm-systemd.c`:662, 694), because they decide the
     dialog's buttons (:2275), and they call with a G_MAXINT timeout (:646-652, 678-684).
10. **Which locker a user gets is a race** (logs/16, 17; a separate finding, UNITY-20261201-003).
    - light-locker is installed (ubuntu-unity-desktop Recommends it). Its autostart file says `NotShowIn=GNOME;Unity;`,
      and systemd's `app-light-locker@autostart.service` fails its condition. Yet a light-locker process is started
      in the Unity session about 118 s after boot.
    - On 2026-12-01 it exited at once ("the screensaver is already running in this session", in the Russian log)
      because compiz already owned `org.gnome.ScreenSaver`, and u-s-d owned `org.freedesktop.ScreenSaver`. On
      2026-11-29, with the same packages, light-locker windows were mapped and its "Сессия заблокирована" screen
      came up on return (logs/03).
    - With light-locker, a lock switches to the greeter VT, so the session becomes inactive again. With Unity's lock
      screen it stays active.
    - **The design has to hold for both.** Round 3 holds nothing across the return, so the locker only matters for
      a request whose grace ends while the user is back but locked; patch 2 treats "locked" like "inactive".

   **The return measured with Unity's lock** (logs/14, M2), with light-locker not running in that boot:
    - After `loginctl activate` the session is Active=yes and stays so (sampled for 35 s), with seat0's active
      session = 3 and VT7 in front.
    - Unity's own lock screen comes up inside the session (LockedHint=yes after 1.2 s) and stays until unlock (here
      `loginctl unlock-session`).
    - compiz is running again; it draws the lock screen.
    - In logs/03 (2026-11-29) the first activation did not stick and the greeter stayed in front. So an activation
      can be brief.


## Decision since round 2

C decided on 2026-12-01: **2B instead of 2A**. Round 2's hold-and-release could not be made safe at a reasonable cost.
- A hold released after the return could power off with no click.
- A second Open makes Unity auto-confirm.
- compiz's late reply bypasses the debounce.
- A dialog could be opened over the lock screen.

A request that would need a dialog in an inactive session is therefore cancelled cleanly and at once. Today it is
dropped too, about 26 s later, and leaves stale dialogs. Telling the user on return is backlog UNITY-20261201-004.
1A and EA stay, with the DC's notes.

C's conditions:
1. The cancel leaves no state behind: no held request, no pending Open, nothing for Unity to show on return. A test
   returns after a cancelled request, checks that nothing appears, and checks that the next normal logout works.
2. The journal warning names the requesting client(s) or inhibitor(s) and the reason (inactive and needs a dialog, or
   logind not "yes").
3. Forced requests are not affected: SIGTERM, SessionRemoved, a logind-initiated shutdown.

## Design (round 3)

**"Present"** below means: the logind session is `Active` and its `LockedHint` is false. csm-systemd already proxies
the Session object (`csm-systemd.c`:428-450). It reads `LockedHint` from the proxy's cached properties, as it does
for `Active` (:155-174), and exposes it on the `CsmSystem` interface as `csm_system_is_present()`. ConsoleKit returns
`active`. Treating "locked" like "inactive" covers DC round 2, finding 6: no end-session dialog is opened while Unity's
lock screen is up.

Four patches on top of +unity8's grace patch, split for review and for upstream (DC round 1, finding 9).

### Patch 1: the grace for every non-forced request (1A)

- `_on_query_end_session_timeout` reads presence unconditionally.
- The grace condition becomes `logout_mode != FORCE && query_clients != NULL && ! present && ! query_grace_used`.
- The "Not responding" skip becomes `FORCE || ! present`.
- No special handling for activation during the grace. Round 2's immediate fire is dropped (DC round 2, finding 5).
  A user who comes back during the grace sees the normal outcome when it ends:
  - present at that point: the foreground path (inhibitors and the dialog);
  - not present: patch 2.
- FORCE skips the grace and the dialog, as today, so forced requests are not affected (condition 3).

### Patch 2: in a session that is not present, cancel instead of asking (2B)

In `end_session_or_report_inhibitors`, two places, both only when `! present`:

- **(a) The dialog branch** (:1343, after the :1314 early return).
  - **Exception:** if `shell_dialog_open` is TRUE, a dialog from the foreground is already up and its answer belongs
    to the user. The path stays as today: `emit_inhibitor_info_to_dialog`. No second Open (DC round 2, finding 4).
  - Otherwise, instead of Open or the Gtk fallback, call a new `cancel_end_session_unattended (manager, reason)`:
    1. `g_warning` naming the action (logout, reboot or shutdown), the reason, and the blockers. The reasons are "the
       session is inactive" or "the session is locked", followed by "and the request needs confirmation". The blockers
       are, for each logout inhibitor, its app id and reason, with JIT ones marked "not responding" or with the
       client's reason.
    2. Set `shell_dialog_wanted = FALSE` and `dialog_action = UNDEFINED`.
    3. Call `cancel_end_session` (:1077). It closes a Cinnamon/Gtk dialog if one runs (none was started here),
       removes the JIT inhibitors, sends CancelEndSession / ShutdownCancelled to clients, and returns to RUNNING with
       `logout_mode`/`logout_type` reset.
    - No Open is ever made on this path, so Unity has nothing pending to show on return (condition 1).
- **(b) The logind gate.** On the early-return branch (:1314, nothing inhibits), when `logout_type` is any of the
  reboot or shutdown types (`REBOOT`, `REBOOT_INTERACT`, `SHUTDOWN`, `SHUTDOWN_INTERACT`):
  - ask logind `CanReboot`/`CanPowerOff` through a new strict helper: only "yes" passes, a 5 s timeout, and an error
    or timeout counts as no;
  - if the answer is not "yes", call `cancel_end_session_unattended` with the reason "logind would not reboot (or
    power off) without asking: <answer>" instead of `end_phase`;
  - a logout makes no logind call and is not gated.
  - By fact 9, in real use this branch cancels every switched-away no-prompt reboot or shutdown. That is the correct
    outcome: logind would refuse, and going on would log the user out with the machine left up.
- **Re-entry.**
  - After the cancel, the phase is RUNNING, so late replies are ignored (`_handle_client_end_session_response`, :3108).
  - A client exit outside QUERY_END_SESSION/END_SESSION does not reach the response path (:2445-2470).
  - There is no hold and no hook, so the re-entrancy of DC round 2, finding 7 cannot occur.
- **What remains of today's paths.**
  - In the foreground (present), `end_session_or_report_inhibitors` is unchanged.
  - `launch_gtk_dialog`'s cancel (:4061-4064) is still reached only when Open fails in the foreground.
- **Remaining gap, documented** (DC round 2, finding 9). The gate is asked at the end of QUERY_END_SESSION, and
  PowerOff/Reboot is called at EXIT, about 30 s later. If logind's answer changes in between (the user's other session
  ends), the old outcome remains: `on_shutdown_prepared(FALSE)` → `csm_quit()`.
  - The gate is asked while cinnamon-session's own block-weak `sleep:shutdown` inhibitor may be held. That is taken
    for SUSPEND-flag app inhibitors (:974-997) and dropped before the attempt (:524, :545). logind's Can* answer is
    "challenge" or "yes" either way; T7 covers it.

### Patch 3: SIGTERM and session removal in any query sub-state (DC round 1, finding 3; round 2, finding 8)

- **SIGTERM.** main.c's `term_or_int_signal_cb` calls a new `csm_manager_terminate()`.
  - In RUNNING it does what it does today: `csm_manager_logout (FORCE)`.
  - In QUERY_END_SESSION, in any sub-state (the grace, an open foreground dialog, a pending Open):
    - set `logout_mode = FORCE` and `logout_type = LOGOUT`;
    - remove `query_timeout_id`;
    - call `end_phase`. END_SESSION then runs with the FORCEFUL flag, and EXIT calls `csm_quit()` (:501-502) with no
      logind call. A session ended from outside never turns into a poweroff of the machine.
  - In END_SESSION or later, nothing: the session is already ending.
- **SessionRemoved.** A new `session-removed` signal is installed in `csm_system_default_init` (`csm-system.c`:41-77)
  and emitted by csm-systemd's existing handler (:569-585). ConsoleKit never emits it. The manager connects to it and
  calls `csm_manager_terminate()`.
- **Why it matters.** With fact 8, this is the only way logind's teardown reaches cinnamon-session on Unity.
- **Condition 3.**
  - These are the forced paths.
  - A logind-initiated shutdown, the active user's poweroff while this session is in the background, still reaches
    us as SessionRemoved or as SIGTERM from systemd's stop of user@1000 (`unity-session.service`,
    `KillMode=control-group`). Both now end the session at once, as a logout.

### Patch 4: END_SESSION does not wait for clients already silent (EA, UNITY-20261129-001)

- `silent_clients`: a list of client ids; ids are never reused.
  - Filled when patch 1's grace drops clients.
  - An id is removed in `_handle_client_end_session_response` and in `on_store_client_removed` (:3312).
  - The list is cleared in `do_phase_query_end_session` and in `cancel_end_session`. It is *not* cleared on
    activation (DC round 2, finding 11).
- `_client_end_session` (:839): the client is still sent EndSession (D-Bus) or its queued SaveYourself (XSMP, fact
  7). When its id is on the list and the session is not present, it is not added to `query_clients`.
- After the foreach in `do_phase_end_session` (:895-900), if `query_clients == NULL`, call `end_phase`, so the phase
  does not wait its 30 s for nobody. `end_phase` clears `phase_timeout_id` (:549-552). Part 2 cannot be pending there,
  so it needs no branch.

### Documented, not changed (DC round 2, finding 10)

- **The last-client exit** (:2586-2590, :2965-2969) calls `end_phase` without the gate. It only fires when every
  client is gone, which leaves nobody to ask.
- **The dialog interface's Restart/Shutdown/Logout** (:2716-2733) are unchanged: they are the user's answers in the
  foreground. With 2B, no stale dialog is left behind to call them from.
- **A second request while QUERY_END_SESSION runs** gets NotInRunning, as today.

## Expected behaviour

| case | +unity8 (measured) | +unity9 |
|---|---|---|
| switched away, Logout(1), compiz silent | ends in about 62 s | ends in about 32 s (patch 4) |
| switched away, RequestShutdown/RequestReboot, no other session (logind: challenge) | cancelled after about 26 s, stale dialogs | grace 30 s, then cancelled cleanly with a journal warning; nothing on return |
| the same with another active session of the user (logind: yes) | the same | grace 30 s, END_SESSION, powers off or reboots in about 32 s |
| switched away, an app inhibitor or a refusing client | cancelled after about 56 s, stale dialogs | grace 30 s; if the blocker is gone by then the request goes on, otherwise it is cancelled cleanly, nothing on return |
| back during the grace, unlocked when it ends | — | the normal foreground dialog |
| back during the grace, still locked when it ends | — | cancelled cleanly (no dialog over the lock screen) |
| SIGTERM or SessionRemoved during the query phase | NotInRunning, ignored | ends at once as a logout, never a poweroff |
| foreground (present) | unchanged | unchanged |

## Tests (target2, +unity9 build)

**Regressions:**
- round-1 cases (logs/02-08);
- -014's switched-away Logout(1);
- `xsmp-slow.c` (answering after the grace: its END_SESSION save is waited for, because its id leaves the list);
- -009/-010;
- a foreground logout with at-spi2-registryd stopped.

**New:**

| # | test |
|---|---|
| T1 | switched-away RequestShutdown, then RequestReboot, with no other mike session, driven by a root timer as in logs/20: cancelled after the grace, journal warning names logind's answer; the guest stays up; return: nothing appears; then a normal foreground logout works (condition 1) |
| T2 | the same with mike's ssh session open (logind "yes"): the guest powers off, and a second run reboots (cold cycles) |
| T3 | app inhibitor held, switched-away Logout(1): cancelled cleanly after the grace, warning names the inhibitor's app id and reason; return: nothing appears (no Unity dialog, no Gtk dialog, no cinnamon-session-quit process); the next foreground logout works |
| T4 | refusing D-Bus client (EndSessionResponse(false)) and a held XSMP interaction: as T3, the warning names the client |
| T5 | a deterministic brief activation: during the grace, `loginctl activate` then `dm-tool switch-to-greeter` within about 1 s; at grace end not present, so cancelled cleanly |
| T6 | back during the grace and unlocked before it ends: the normal Unity dialog. Back and still locked: cancelled cleanly, nothing over the lock screen |
| T7 | a suspend-only (media-player style) inhibitor plus a switched-away RequestShutdown: the gate's answer is recorded and the outcome matches it |
| T8 | SIGTERM (`systemctl --user kill -s TERM unity-session.service`) during the grace, and `loginctl terminate-session` during the grace after a RequestShutdown: the session ends at once as a logout; the guest stays up |
| T9 | every remaining client silent (only compiz): END_SESSION ends at once, not after 30 s |
| T10 | cancel while QUERY_END_SESSION runs (dialog interface Cancel in the foreground): RUNNING, and no client receives EndSession |

## Questions for the Challenger (round 3)

1. Is `cancel_end_session_unattended` → `cancel_end_session` enough to leave no state behind (condition 1), given
   that Unity was never sent Open on this path?
2. Presence as `Active && ! LockedHint`: is reading LockedHint from the session proxy's cached properties reliable,
   and does it cover light-locker (which makes the session inactive) as well as Unity's own lock screen?
3. Patch 3 in QUERY_END_SESSION while a synchronous Open is in flight: the SIGTERM handler runs from the main loop, so
   only after Open returns. Is anything else needed?

## Round-2 findings and where they are answered

| # | finding | answer |
|---|---|---|
| 1 | the hold is not sticky | no hold any more (2B) |
| 2 | a (b)-hold powers off on return with no click | no hold; the gate cancels instead |
| 3 | mike's "yes" was the ssh session | fact 9 re-measured (logs/20); the expected-behaviour table; T1/T2 split |
| 4 | a second Open auto-confirms | no Open on the cancel path; the `shell_dialog_open` exception keeps a single Open per request |
| 5 | patch 1's activation fire | dropped; the grace ends normally |
| 6 | a dialog over the lock screen | presence includes `! LockedHint`; T6 |
| 7 | re-entrant hook | no hook any more |
| 8 | SIGTERM/SessionRemoved before the hold | patch 3 applies in any QUERY sub-state; T8 |
| 9 | gate details | the strict helper with a 5 s timeout, all four types, the remaining gap documented, T7 |
| 10 | two bypasses | documented (last-client exit, dialog methods) |
| 11 | EA notes | the list is not cleared on activation; the part-2 branch is dropped |
| 12 | patch-1 timing | moot (no activation fire) |
| 13 | where the signal is installed | `csm_system_default_init` |
| 14 | Unity's Open semantics | only the foreground path opens; unchanged from today |
| 15 | tests | T1-T10 |
