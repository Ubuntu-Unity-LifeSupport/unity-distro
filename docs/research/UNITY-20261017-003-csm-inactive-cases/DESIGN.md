# UNITY-20261017-003 + UNITY-20261129-001: end-session requests in an inactive session (cinnamon-session +unity9)

Agent B. **Round 2**, 2026-12-01, for the Design Challenger. Round 1 (2026-11-29) was REVISE; dc-round1.md has the
findings, and the table at the end says where each is answered. No code yet. C approved bundling both tasks into one
design and one +unity9 build. Line numbers refer to the patched 6.4.2-1+unity8 tree.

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
9. **Would logind power off or reboot for an inactive session?** pkcheck was run against cinnamon-session's own pid,
   with `org.freedesktop.login1.power-off`/`reboot` (logs/13, M1).
   - mike, an administrator (sudo group), with mike's session inactive: **authorized** (rc 0). This held with the
     greeter in front and with utest's tty session active. `CanPowerOff`/`CanReboot` say "yes".
   - utest, not an administrator, with its session inactive: **challenge** (rc 2). That stayed so after `usermod -aG
     sudo` on the running process.
   - The policy's implicit "inactive" is `auth_admin_keep`. No rules.d file or .pkla grants login1 power-off or
     reboot, and mike has no temporary authorization.
   - A process in mike's remote ssh session gets challenge (rc 2) for power-off, reboot and suspend (logs/17).
   - So mike's "yes" is tied to his local seat0 session, active or not, and to cinnamon-session's process outside it.
     **The mechanism is not determined (open note, time-boxed).** The design does not depend on it.
   - So DC finding 1 (logged out, machine still up) is real for a user polkit would challenge.
   - `csm_system_can_stop/can_restart` count "challenge" as yes (`csm-systemd.c`:662, 694), because they decide the
     dialog's buttons (:2275).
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
    - **The design has to hold for both**, and it does: the 2 s release re-checks `active`, and a held request waits
      until the session is active after the unlock.

   **The return measured with Unity's lock** (logs/14, M2), with light-locker not running in that boot:
    - After `loginctl activate` the session is Active=yes and stays so (sampled for 35 s), with seat0's active
      session = 3 and VT7 in front.
    - Unity's own lock screen comes up inside the session (LockedHint=yes after 1.2 s) and stays until unlock (here
      `loginctl unlock-session`).
    - compiz is running again; it draws the lock screen.
    - In logs/03 (2026-11-29) the first activation did not stick and the greeter stayed in front. So an activation
      can be brief.

## Design (round 2)

Three patches on top of +unity8's grace patch. They are separate so that each can be judged, and taken upstream, on
its own (DC #9).

### Patch 1: the grace for every non-forced request (1A)

1. `_on_query_end_session_timeout`:
   - read `active` unconditionally (DC #6);
   - the grace condition becomes `logout_mode != FORCE && query_clients != NULL && ! active && ! query_grace_used`;
   - the "Not responding" skip stays `FORCE || ! active`.
   - This covers no-prompt reboot/shutdown, `Logout(0)` with the prompt disabled, and Unity's pre-confirmation NORMAL
     (fact 6). With `shell_dialog_wanted` set, the dialog is still asked for after the grace (:1314, :1343), so no
     confirmation is skipped. The foreground is unchanged: `active` is TRUE, so there is no grace.
2. **Activation during the grace** (`notify::active` turning TRUE while `query_grace_used` and `query_timeout_id` are
   set): remove the timeout and call `_on_query_end_session_timeout` at once. It then sees `active` and adds the
   inhibitors as in the foreground (DC #6).

### Patch 2: hold the request while the session is inactive (2A, with DC #1-#4)

**State.** `end_session_held` (gboolean) and `release_id` (a timeout source).

**Where the hold is taken (DC #4).** Two places, both only when `! active`:
- (a) In `end_session_or_report_inhibitors`, on the branch that would open a dialog (:1343, after the :1314 early
  return): set `end_session_held`, set `dialog_action` to the action, and return. No Open call and no Gtk fallback.
  - The Cinnamon/Gtk path, where a dialog is already shown, is unchanged: it gets `emit_inhibitor_info_to_dialog`.
- (b) **The logind check (DC #1).** In `end_session_or_report_inhibitors`' early-return branch (nothing inhibits, so
  `end_phase` would go on), when `logout_type` is reboot or shutdown:
  - ask logind `CanReboot`/`CanPowerOff` with a new strict helper that accepts only "yes";
  - if the answer is not "yes", hold as in (a) instead of calling `end_phase`;
  - so a user polkit would challenge (fact 9) is never logged out with the machine left up. The gate does not depend
    on why a given user gets "yes" or "challenge": it asks the question that decides the outcome, from the process
    that will make the call;
  - a logout makes no logind call and is not affected.

**What happens while held.**
- A late OK reply, a client that disconnects, or an inhibitor going away re-runs `end_session_or_report_inhibitors`
  through `query_end_session_complete` (fact 5). If nothing inhibits any more (and logind says "yes" for
  reboot/shutdown), the request goes on while the user is away, exactly as it would in the foreground.
  `end_session_held` is cleared on that path. This answers round 1's question 4: yes, it then proceeds.
- An inhibitor removal alone does not re-run it (:3494). The design adds, in `on_store_inhibitor_removed`: if
  `end_session_held` and the phase is QUERY_END_SESSION, call `end_session_or_report_inhibitors`. That covers an app
  that finishes its copy while the user is away. The foreground does not need it (its dialog follows the inhibitor
  list), and the call is guarded on the hold.
- A second request gets NotInRunning, as in the foreground. New clients are refused (RegisterClient, :1833), as in the
  foreground. Both are documented, not changed.
- The dialog interface's Restart/Shutdown/Logout have no phase check (:2715-2733). While held, nothing that a held
  request opens can call them. A stale Gtk dialog from before +unity9 cannot exist after the upgrade (+unity9 spawns
  none for an inactive session). Documented, not changed (DC #8).

**Release on activation (DC #2).**
- On `notify::active` turning TRUE with `end_session_held`, start a one-shot 2 s timeout (`release_id`). It is reset
  if activation repeats.
- When it fires: if the phase is still QUERY_END_SESSION, `end_session_held` is still set, and `active` is still TRUE,
  clear the hold and call `end_session_or_report_inhibitors`. That re-checks the inhibitors and, for reboot/shutdown,
  logind. Now that the session is active, it takes the normal path: Unity's dialog with the inhibitor list. Unity's
  lock screen covers it until unlock (fact 10).
- If `active` is FALSE again (a brief activation, logs/03), stay held.
- **No fall-through to the cancel.** If `open_shell_dialog` fails during a release:
  - inactive again: re-hold;
  - still active (the shell really cannot show a dialog): cancel cleanly with a journal warning and spawn no Gtk
    dialog. That is 2B as the fallback, the one the DC named.
  - In `launch_gtk_dialog`, the "previous dialog may have exited" cancel (:4061-4064) is not reached on these paths.
- `open_shell_dialog` stays synchronous. On release, compiz has been running for 2 s (it recovers about 0.3 s after VT
  enter, UNITY-20261017-002), so the 25 s Open is not expected to time out. Making Open asynchronous would touch the
  shell dialog code the foreground uses; not proposed.

**SIGTERM and session removal while held (DC #3).**
- SIGTERM: `term_or_int_signal_cb` (main.c) calls `csm_manager_logout (FORCE)`, which returns NotInRunning outside
  RUNNING (:3215). Add an exported `csm_manager_terminate()` that main.c calls instead:
  - in RUNNING it does what it does today (FORCE logout);
  - in QUERY_END_SESSION with `end_session_held` it sets `logout_mode = FORCE`, **`logout_type = LOGOUT`**, clears the
    hold, and calls `end_phase`;
  - the session ends without waiting for inhibitors (FORCE ignores them, :1009), and without asking logind to power
    off or reboot. A SIGTERM means the session is being ended from outside, and a held shutdown must not turn into a
    poweroff of the whole machine.
- `SessionRemoved`: `csm-systemd` emits a new `session-removed` signal on the `CsmSystem` interface (internal API).
  The manager connects to it and does the same as `csm_manager_terminate()` when held. Outside a hold it only logs, as
  today.
- With M3 (fact 8), session removal is the case that matters for Unity: logind's teardown does not reach
  cinnamon-session by itself.

**Clearing the hold.** `end_session_held` is cleared, and `release_id` removed, in `cancel_end_session`,
`do_phase_query_end_session`, `end_phase`, and at release.

### Patch 3: END_SESSION does not wait for clients already silent (EA, UNITY-20261129-001, with DC #5)

- `silent_clients`: a list of client ids (ids are never reused).
  - Filled in `_on_query_end_session_timeout` with the clients the inactive grace drops.
  - An id is removed in `_handle_client_end_session_response` (the client answered) and in `on_store_client_removed`
    (:3312, it went away).
  - Cleared in `do_phase_query_end_session`, in `cancel_end_session`, and on `notify::active` turning TRUE (DC #5a).
- `_client_end_session` (:839): the client is still sent EndSession (D-Bus) or its queued SaveYourself (XSMP, fact 7).
  When its id is on the list **and the session is inactive**, it is not added to `query_clients`.
- After the foreach in `do_phase_end_session` (:895-900): if `query_clients == NULL`, call `end_phase`, or part 2 if
  `next_query_clients` is set. Otherwise the phase would wait its 30 s timeout for nobody (DC #5b).
- A dropped client that answers later in END_SESSION with do_last joins `next_query_clients` (:3169-3172), as today.

## Expected behaviour

| case | +unity8 (measured) | +unity9 |
|---|---|---|
| switched away, Logout(1), compiz silent | ends in about 62 s | ends in about 32 s (patch 3) |
| switched away, RequestShutdown/RequestReboot, compiz silent, logind "yes" (admin) | cancelled after about 26 s; stale dialogs | grace 30 s, then END_SESSION; powers off or reboots in about 32 s |
| the same, logind "challenge" (not admin) | cancelled after about 26 s; stale dialogs | held; on return, Unity's dialog (where polkit can ask) |
| switched away, an app inhibitor or a refusing client | cancelled after about 56 s; stale dialogs | held; it goes on by itself if the inhibitor goes or the client agrees, otherwise Unity's dialog on return |
| held, then SIGTERM or logind SessionRemoved | (no hold today) | the session ends at once as a logout, never as a poweroff or reboot |
| foreground, any case | unchanged | unchanged |

## Tests (target2, +unity9 build)

**Regressions:**
- the round-1 cases (logs/02-08) with b003.sh;
- -014's switched-away Logout(1);
- `xsmp-slow.c`;
- -009/-010 (once per client, watch id);
- a foreground logout with at-spi2-registryd stopped.

**New:**

| # | test |
|---|---|
| T1 | a real switched-away RequestShutdown as mike (logind "yes"): the guest powers off. A real RequestReboot: the guest reboots. These replace the block-inhibitor run (DC #1) and are done as cold cycles |
| T2 | RequestShutdown from a non-admin user's switched-away graphical session. Needs a temporary non-admin user with a Unity session, logged in through the greeter; the password is throwaway, by May's rule of 2026-12-01. Expected: held, no logout; on return Unity's dialog |
| T3 | an app inhibitor held, switched-away Logout(1), then: (a) the inhibitor is released while away, so the logout goes on; (b) return with the inhibitor still held, so Unity's dialog appears after the 2 s release (lock screen, then unlock) |
| T3c | T3b with light-locker as the locker (a boot where it won the race, or light-locker started by hand before compiz takes the name, if that can be done without changing packages): the lock makes the session inactive again, so the request stays held until the unlock; then Unity's dialog |
| T4 | a refusing D-Bus client agrees (EndSessionResponse(true)) while held, so the logout goes on |
| T5 | held, then `systemctl --user stop unity-session.service` (SIGTERM): the session ends as a logout. Held, then `loginctl terminate-session`: SessionRemoved, the session ends as a logout, and the guest stays up after a held shutdown |
| T6 | `xsmp-slow.c` answering after the grace while held. Its END_SESSION save is waited for (it left the silent list) |
| T7 | every remaining client on the silent list (only compiz silent): END_SESSION ends at once, not after 30 s |
| T8 | activation during the grace: Unity's dialog appears at once, not after the rest of the 30 s |

## Questions for the Challenger (round 2)

1. Patch 2(b): is logind's strict "yes", asked by cinnamon-session itself just before it would go on, the right gate?
   The design does not rely on any user getting "yes" (fact 9's mechanism is not determined). The same question,
   asked by the same process, is what decides whether logind's PowerOff/Reboot will succeed without asking anyone. "yes"
   goes on, and anything else holds.
2. `csm_manager_terminate()` turning a held reboot/shutdown into a plain logout on SIGTERM or SessionRemoved: agreed?
3. The inhibitor-removed hook while held: any risk to the foreground or Cinnamon paths, given that it is guarded on
   `end_session_held`?
4. Is anything still missing, for example the session manager's own exit when held at EXIT, or the `logout_type`
   re-check after a release?

## Round-1 findings and where they are answered

| # | finding | answer |
|---|---|---|
| 1 | logged out without powering off | fact 9 (measured), patch 2(b) strict logind gate, T1/T2 |
| 2 | brief activation, Open's fall-through to the cancel | fact 10, the 2 s release with re-check, no fall-through (re-hold or a clean cancel), T3b |
| 3 | SIGTERM and SessionRemoved ignored while held | fact 8 (cgroup), `csm_manager_terminate()`, the `session-removed` signal, T5 |
| 4 | where the hold sits, re-entry, dialog_action, clearing | patch 2 "Where the hold is taken", "What happens while held", "Clearing the hold" |
| 5 | EA against 2A; empty wait list | patch 3 removal and clear rules, the end_phase after the foreach, T6/T7 |
| 6 | read active unconditionally; activation during the grace | patch 1, T8 |
| 7 | the wording on sending to dropped clients | fact 7, patch 3 |
| 8 | missing cases | patch 2 notes (dialog methods, RegisterClient), tests T1-T8 |
| 9 | patch split | three patches |
