# UNITY-20261017-003 + UNITY-20261129-001: end-session requests in an inactive session (cinnamon-session +unity9)

Agent B, 2026-11-29. Round 1, for the Design Challenger: **REVISE** (dc-round1.md). Round 2 waits for the measurements listed in README.md, "Before round 2". No code yet. C approved bundling both tasks into one design and one
+unity9 build. The measurements are in README.md (logs/02-08). Line numbers refer to the patched 6.4.2-1+unity8 tree.

## The facts the choice rests on

1. **+unity8's grace covers only Logout(1).**
   - The grace in `_on_query_end_session_timeout` is keyed on `logout_mode == NO_CONFIRMATION`.
   - Only `request_logout()` sets `logout_mode`.
   - `RequestReboot`/`RequestShutdown`, the no-prompt reboot and power-off, go through `request_reboot()`/`request_shutdown()` (:3858). These set only `logout_type`, so `logout_mode` stays NORMAL.
   - A silent client (compiz while switched away, UNITY-20261017-002) therefore gets a "Not responding" inhibitor after 1 s (logs/02, 03).
2. **Every inhibited request in an inactive session ends the same way** (logs/02, 03, 05, 06, 07):
   1. `end_session_or_report_inhibitors` calls `open_shell_dialog`.
   2. Unity's dialog is drawn by compiz, which Xorg's AIGLX has suspended (-002), so the call times out after 25 s.
   3. `launch_gtk_dialog` finds the manager still in QUERY_END_SESSION and logs CRITICAL "Session not in running phase". It calls `cancel_end_session` (:4063) and spawns the Gtk dialog.
   4. Result: the session is RUNNING again, the request was **silently cancelled** about 26 s after the grace ended (about 56 s after the request), and the requesting program was not told.
   5. When the user returns, a stale Gtk dialog is waiting. In logs/02, Unity's own dialog appeared on top of it too, once compiz resumed and handled the queued request.
   - This happens with: no-prompt reboot (02), no-prompt shutdown (03), a D-Bus client's `EndSessionResponse(false)` (05), an application's logout Inhibit (06), and an XSMP client holding an interaction (07).
   - The task title said "an invisible dialog", but nothing hangs. The request is dropped, and a confirmation is left behind for a request that no longer exists.
3. **What is_ok=FALSE means for XSMP.**
   - `SaveYourselfDone(False)` is reported as `is_ok=TRUE` (`csm-xsmp-client.c`:1253). It is an ordinary late answer, and the logout ended normally in logs/04.
   - XSMP's refusal is an InteractRequest (:1198) that is not finished with InteractDone. That is an editor asking its user (logs/07).
   - The D-Bus equivalent is `EndSessionResponse(false)` (logs/05).
4. **The foreground case works as designed** (logs/08). With an app inhibitor and a foreground Logout(1), Unity's dialog appears at once and the session waits in QUERY_END_SESSION for the user.
5. **Removing an inhibitor does not move the query phase on** (`on_store_inhibitor_removed`, :3494). Only the dialog's answer, or a cancel, does.
6. **No upstream rule** (upstream-sweep.md). Neither cinnamon-session master/6.8.0 nor gnome-session main reads the active state in end-session logic. gnome-session's `df8cf27b` (51.0) states the direction "the shell enforces blocking inhibitors, the session manager ignores them". The patches for that are unreleased, and the direction is about a shutdown requested from the *active* session.
7. **UNITY-20261129-001, option E** (UNITY-20261017-002 DESIGN, E; -009 logs/16):
   - In a switched-away Logout(1), the client that was silent through the query grace (compiz) is sent END_SESSION's SaveYourself too.
   - END_SESSION then waits its full 30 s phase timeout for it, so the logout takes about 62 s instead of about 32 s.
   - The reason it was silent, the AIGLX suspension, is still in effect for the whole inactive period.

## Options

### Case 1: no-prompt reboot/shutdown (UNITY-20261017-003)

**1A. The grace applies to every non-forced request (recommended).** Change the condition from `logout_mode == NO_CONFIRMATION` to `logout_mode != FORCE`.
- FORCE already skips the inhibitors, so nothing changes there.
- NORMAL reaches the query phase in three ways: after the user has confirmed (`user_logout` shows the prompt first when it is enabled), from `Logout(0)` with the prompt disabled, or from `request_reboot()`/`request_shutdown()`.
- In an inactive session, nobody can answer either way.
- It is a one-line change in the +unity8 patch's own hunk, and the grace stays limited to `! active`.

**1B. Set `logout_mode = NO_CONFIRMATION` in `request_reboot()`/`request_shutdown()`.**
- Every other reader of `logout_mode` compares with FORCE (:878, 911, 1009, 1442, 1488, 1974, 3122), apart from the debug text (:1497). So this is nearly equivalent for reboot/shutdown.
- Rejected against 1A because it leaves one more NORMAL path out: `Logout(0)` with the logout prompt disabled goes straight to `request_logout(NORMAL)` (`user_logout`, :4367), and an inactive session would still get no grace there.

### Cases 2 and 3: a refusing client or an app inhibitor, after the grace (UNITY-20261017-003)

After 1A, these are the remaining ways an inactive session reaches the dialog path.

**2A. Hold the request until the session is active, then ask (recommended).**
- In `end_session_or_report_inhibitors`, when the session is inactive, open no dialog and mark the request as waiting for the user.
- On the system's `notify::active` turning TRUE while still in QUERY_END_SESSION with the mark set, take the normal path: open the shell dialog with the inhibitor list, as in the foreground (logs/08).
- Pros:
  - Nothing is lost: the refusing client's unsaved work, or the app's copy or burn, is protected.
  - The user decides on return, with the same dialog as in the foreground.
  - No 25 s timeout, no CRITICAL, no stale duplicate dialogs.
- Cons:
  - The requester waits for as long as the user is away. Logout/RequestShutdown already return at once (logs: `gdbus: ()`), so no caller blocks.
  - A second Logout while waiting gets NotInRunning, the same as in the foreground.
  - When the user returns, compiz needs about 0.3 s after VT enter (-002) and is still working through its backlog. The shell dialog's 25 s timeout covers that.
  - With light-locker, the session becomes active behind the lock screen (logs/03, 05, 06, 07: `Active=no` until it was activated again), so the dialog appears after unlock. That is the right place for it.

**2B. Cancel at once, cleanly.**
- When inactive, call `cancel_end_session` straight away, with a warning in the journal, and spawn no dialog.
- That is what happens today after 26 s, minus the stale dialogs.
- Pros: simplest; nothing lingers.
- Cons: the request is lost without anyone being told, and the user never learns it was made.

**2C. Ignore the inhibitors and end the session** (gnome-session's stated direction). Rejected: an app inhibitor and an interaction exist to protect data, and here nobody has confirmed.

### UNITY-20261129-001: END_SESSION and a client already silent

**EA. Don't wait in END_SESSION for clients dropped by the inactive grace (recommended).**
- When the grace drops clients (`! active` at its end), keep their ids in a list in the manager. The list is cleared in `do_phase_query_end_session` and `cancel_end_session`.
- In END_SESSION, `_client_end_session` still sends them their SaveYourself, so a client that has recovered can save. It does not add them to `query_clients`, so the phase does not wait for them.
- Gain: a switched-away Logout(1) goes from about 62 s to about 32 s.
- Cost:
  - The save of a client that recovers between the phases and answers late is not waited for. That is unlikely while the session is inactive (-002), and the client still gets Die in EXIT.
  - An ordinary slow client is not affected: it answered in the query phase, so it is not on the list. -014 round 2's `xsmp-slow.c` must still pass.

**EB. A short END_SESSION timeout (for example 5 s) when the list is not empty.** Rejected against EA: it also cuts the time of the clients that did answer.

## Recommendation

1A + 2A + EA, in one patch on top of +unity8's grace patch, as a new quilt patch: "Hold end-session requests of an inactive session for the user, and don't wait for clients that are already silent". Changelog 6.4.2-1+unity9.

Expected after the change:

| case | today (+unity8) | +unity9 |
|---|---|---|
| switched-away Logout(1), compiz silent, no other inhibitor | ends in about 62 s | ends in about 32 s (EA) |
| switched-away RequestShutdown/RequestReboot, compiz silent | cancelled after about 26 s, stale dialogs | grace 30 s, then END_SESSION; powers off or reboots in about 32 s |
| switched-away, an app inhibitor or a refusing client | cancelled after about 56 s, stale dialogs | held; on return Unity's dialog asks, as in the foreground |
| foreground, any case | unchanged | unchanged |

Tests on target2:
- the five away cases (logs/02-07 scripts);
- the foreground control (08);
- -014's switched-away Logout(1) and `xsmp-slow.c`;
- -009/-010 regressions (once per client, watch id);
- a foreground logout with at-spi2-registryd stopped (-009 logs/19).

## Questions for the Challenger

1. 2A or 2B: should an inactive session hold a protected request until the user returns, or drop it at once?
2. 1A: is `!= FORCE` a safe widening, or should it name the reboot/shutdown types explicitly?
3. EA: is sending SaveYourself without waiting acceptable, or should silent clients get no END_SESSION message at all?
4. Is anything missing: another way into `end_session_or_report_inhibitors` in an inactive session, or a state that 2A's `notify::active` would miss (for example, the session ending while it waits)?
