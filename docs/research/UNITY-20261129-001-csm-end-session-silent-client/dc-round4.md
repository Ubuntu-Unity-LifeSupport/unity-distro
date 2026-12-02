# Design Challenger, round 4: part 1 (2026-12-01)

An ephemeral general-purpose subagent, read-only, with this card's DESIGN.md (part 1), the -003 card's design and DC rounds 1-3, and the patched +unity8 tree.

VERDICT: REVISE

Line numbers refer to the patched +unity8 tree under `.../scratchpad/cs-u8/cinnamon-session/cinnamon-session/`.

**Blocking**

1. **Patch B, RUNNING: the lockdown bypass does not work.** `request_logout` calls `end_phase` (csm-manager.c:3910-3918), and `end_phase` checks lockdown again in RUNNING (:565-569). With `disable-log-out=true` it sets `start_next_phase = FALSE`, so P4 fails.
   - Worse, the latch is then set while the phase stays RUNNING. D-Bus RequestShutdown/RequestReboot (:2356, :2380) are only refused outside RUNNING, so they still work and overwrite `logout_type` (:3867, :3878).
   - **Required:** skip the lockdown check in `end_phase` when `terminating` is set, or have terminate move to QUERY itself.

2. **Patch B, QUERY and RUNNING: the forced end is not "at once"; END_SESSION still waits 30 s for compiz.**
   - Terminate in the grace calls `end_phase`. That removes `query_timeout_id` (:543-546) before `_on_query_end_session_timeout` can put compiz on `silent_clients`. `do_phase_end_session` then sends compiz its SaveYourself and waits the full `CSM_MANAGER_PHASE_TIMEOUT` (:886-895).
   - RUNNING terminate in a switched-away session goes the same way. Under FORCE, `active` is never read (:1415-1417), so nothing is recorded at :1442.
   - P5 and P6 as written ("at once") will fail.
   - **Required:** when terminating, skip clients that never answered the query, regardless of Active: either move `query_clients` onto the silent list at terminate time, or skip by "on the list" alone while latched. Otherwise state about 30 s and fix P5/P6.

3. **Patch B: what a second terminate does is not specified, and END_SESSION drops in-flight saves.**
   - SessionRemoved is usually followed by SIGTERM: user@1000 stops after the last session. In a Cinnamon session in the session scope, the SIGTERM comes first. With the table as written, the second call hits the END_SESSION row and `end_phase` goes straight to EXIT, killing clients mid-save.
   - The END_SESSION row also gives a SIGTERM during an ordinary foreground logout zero save time, while the QUERY row gives up to 30 s. That is inconsistent.
   - **Required:** a repeat call while latched is a no-op. In END_SESSION, latch, set FORCE/LOGOUT and keep the phase timeout (30 s fits inside systemd's 90 s). Do not call `end_phase` there, or justify it.

4. **Patch B: no row for phases before RUNNING.** A naive default branch to `request_logout` would call `end_phase` in a startup phase and step to the next startup phase (:556-565, :588-591).
   - **Required:** specify STARTUP…APPLICATION: either ignore as today (NotInRunning, :3215), or call `csm_quit()`.

5. **Patch A: P2 contradicts the code, and P3 cannot happen as worded.**
   - When the grace runs out inactive, the path to END_SESSION runs in the same tick: :1474 → :1314-1317 → `end_phase` → `do_phase_end_session`. A client answering after the grace is therefore already skipped. If compiz is skipped too, `query_clients == NULL` → `end_phase` → EXIT → `_client_stop` (:956-963), and xsmp-slow is stopped before it saves.
   - Removing the id on an answer only matters while QUERY is held (the dialog path with an app inhibitor).
   - -014 round 2 answered 3 s late, inside the grace (009 README:70). That is the regression to keep, not "after the grace".
   - P3: Active is read once, at the foreach, in the same tick as the drop. "Made active during END_SESSION" never restores the wait.
   - **Required:**
     - Rewrite P2: a client answering after the grace is not waited for (state this as an accepted trade-off), and xsmp-slow answering inside the grace still saves.
     - Rewrite P3 as the reachable case: a switched-away Logout(1) with an app inhibitor, so the dialog holds QUERY after the drop. The user returns and confirms. END_SESSION waits for compiz.

**Non-blocking**

6. **The early `end_phase` after the foreach also fires in the foreground** when every `csm_client_end_session` failed (:847-851: not added). Today that waits 30 s. Make it conditional on at least one client skipped as silent, or state the change.

7. **Clear the dialog flags in the RUNNING branch too** (`shell_dialog_wanted`, `shell_dialog_open`, `dialog_action`). `shell_dialog_wanted` is set at :4295 and cleared only at :1348; `cancel_end_session` (:1078-1110) leaves it set. If it is stale, the forced logout opens Unity's dialog at :1314/:1343. If that Open fails, `launch_gtk_dialog` (:4060-4066) still spawns a dialog once `cancel_end_session` has returned early.

8. **Order inside `do_inhibit_dialog_action`:** the latch check must come before the switch. Terminate sets `dialog_action = UNDEFINED`, so IgnoreInhibitors (:2741-2744) would otherwise reach `g_assert_not_reached` (:1288).
   - Also latch the dialog methods Suspend, Hibernate and SwitchUser (:2706-2729): a dying session should not suspend the machine.

9. **EXIT row:** `quit_requested == FALSE` cannot happen in EXIT, because `do_phase_exit` calls `end_phase` → `csm_manager_quit` synchronously (:956-963, :494-496).
   - Real gap: Reboot/PowerOff is sent with interactive=TRUE and a G_MAXINT timeout (csm-systemd.c:518-557), and may wait on polkit. If SessionRemoved then arrives, nothing happens and cinnamon-session lingers, with no SIGTERM ever coming (Fact 2).
   - **Recommend:** in EXIT with the shutdown-prepared callback still pending, terminate calls `csm_quit()`. The request is already with logind, and the delay inhibitor fd closes on exit.

10. **SessionRemoved emission (csm-systemd.c:569-585):** emit it as the last statement, after the proxy cleanup. It is our own session only (:573-575), which is correct. The ConsoleKit build is fine: csm-consolekit.c is always compiled (meson.build:34) and simply never emits.

11. **main.c:109-117, returning FALSE is fine.** When the source is removed, GLib restores SIG_DFL. A second SIGTERM therefore kills the process at once, which is an acceptable escalation. Fact 3's "not handled either" should say that.

12. **Inhibitors and Cinnamon:**
    - The block-weak and delay inhibitor code is not touched. The delay inhibitor is taken only in `attempt_*` (csm-systemd.c:524, 545).
    - The block-weak lock is held until exit, up to the END_SESSION wait. Note this for the "other user powers off" claim.
    - Cinnamon sessions change too: SIGTERM now ends them even under lockdown, and SIGTERM plus SessionRemoved both arrive (finding 3).
    - When part 2 lands, 2B's changes to `cancel_end_session` must sit after the latch's early return.

13. **Tests:**
    - P6: `terminate-session` also kills Xorg, so the end may come from the last client disconnecting (:2964-2969). The journal must show the "was removed" line, then terminate, before the X clients go.
    - P7: `shell_dialog_open` is FALSE after terminate, so `on_shell_dialog_signal` returns at :4181 whatever the latch does. P7 therefore does not prove the latch. Also check in the journal who called PowerOff (Unity or csm).
    - Add:
      - SIGTERM then SessionRemoved (a repeat call);
      - SIGTERM in END_SESSION during a foreground logout: saves are kept;
      - the dialog interface's IgnoreInhibitors and Cancel after terminate: no assert;
      - SessionRemoved while a confirmed reboot is pending (Q2);
      - a Cinnamon (non-Unity) SIGTERM smoke test.

**Answers to the design's questions**

1. **Is the latch complete?** Not yet. Fix findings 1 (the RUNNING lockdown check in `end_phase`), 3 (a second terminate), 7 (`launch_gtk_dialog` still spawning a dialog) and 8 (the assert, and Suspend/Hibernate/SwitchUser).
   - Once the phase has left RUNNING, the D-Bus Logout/Shutdown/Reboot/RequestShutdown/RequestReboot methods (:2206, :2239, :2294, :2356, :2380), `user_logout` (:4352) and the XSMP logout request are already safe.
   - `cancel_end_session` in EXIT would otherwise return to RUNNING (:1081 guards only `< QUERY`), so the latch there is needed.
2. **EXIT with a reboot/shutdown already requested: do nothing?** Agreed for SIGTERM while PrepareForShutdown is on its way. For a request still waiting on logind/polkit, `csm_quit` instead (finding 9).
3. **Is plain Active safe enough for EA in part 1?** Yes. EA decides in the same tick as the +unity8 grace drop, which itself keys on plain Active (:1416). It cannot be wronger than the grace, and a user who has come back only gets today's wait.
