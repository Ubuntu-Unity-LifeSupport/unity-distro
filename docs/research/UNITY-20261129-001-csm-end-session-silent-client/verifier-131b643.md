# Verifier: cinnamon-session 6.4.2-1+unity9, package 131b643 (2026-12-01)

An independent ephemeral general-purpose subagent, read-only.

VERDICT: PASS

**Blocking findings:** none.

**1. Code vs design (patches applied with quilt in /tmp/claude-1000/-home-claude/b7902aab-1709-4ec2-8775-3ae2d48a2d1f/scratchpad/verify-u9/u9)**

Patch A and patch B match DESIGN.md and conditions C1-C5. Line numbers are in the patched `csm-manager.c` unless another file is named.

*Patch A: the silent list and END_SESSION*
- **Silent list:**
  - Ids are copied on add and freed on remove.
  - Added in the grace drop when `! active` (:1508-1510) and by the QUERY terminate (:3317-3318).
  - Removed on an end-session answer (:3192) and in `on_store_client_removed`.
  - Cleared in `do_phase_query_end_session` (:1578), `cancel_end_session` after the latch, and dispose.
- **Skip rule:** applies when `! active || terminating` (:923). `active` is read with `g_object_get` (C5).
- **Early end of END_SESSION:** only when at least one client was skipped and `query_clients == NULL` (:944-946).
- **part_2:** the new fields are initialised there (C5).

*Patch B: `csm_manager_terminate`*
- Acts once (:3293).
- The three dialog fields are cleared.
- Each phase does what the design table says:
  - RUNNING: `request_logout(FORCE)`. The lockdown check in `end_phase` is skipped while terminating (:570).
  - QUERY: FORCE + LOGOUT, the query timer removed, unanswered clients moved to the silent list, then `end_phase`.
  - END_SESSION: no `end_phase`, so the phase timeout is kept.
  - EXIT: `csm_quit` unconditionally (C4).
  - Before RUNNING: the phase is set to EXIT, then `csm_quit` (C5).
- **C1:** while terminating, `_on_query_end_session_timeout` reads `active` (:1481).

*Latch*
- `cancel_end_session` returns early, right after its existing phase guard (:1141).
- `do_inhibit_dialog_action` checks the latch first, before the switch that holds the assert (:1332).
- `on_shell_dialog_signal` (:4328) and `launch_gtk_dialog` (:4198) are latched.
- All dialog methods except GetCapabilities are latched (:2778). Every one of them has no output arguments, so returning NULL is correct.

*Other checks*
- The `session-removed` signal is installed in `csm_system_default_init` and emitted as the last statement of the SessionRemoved handler (`csm-systemd.c`:586).
- The session-source line is logged at warning level (`csm-systemd.c`:332).
- The only place that returns to RUNNING is `cancel_end_session` (:1165), and it is latched.
- FORCE makes `csm_manager_is_logout_inhibited` false, so a terminate in RUNNING with an app inhibitor cannot get stuck on a dialog.
- No memory or NULL problems found.

**2. Build records**
- The manifest matches commit 131b643 and tree 94cd8f30.
- All 8 artifact sha256s match the files in build-unity9/, and the log sha256 matches.
- The `.debian.tar.xz` contents are identical to `git archive 131b643 debian`.
- Chroot 20261129T135236Z; `Lintian: pass` (log :4867); `Status: successful` (:4873).
- The warnings in changed files were already there before: `csm-manager.c`:3811 and `csm-systemd.c`:351 (`g_type_class_add_private`), and `csm-manager.c`:1181 (`fscanf`). There are none in `main.c` or `csm-system.c`.
- The orig sha c2021caa… matches the +unity5 and +unity7 manifests.

**3. Tests**
- Every table row is supported by its log: P1 31.4 s, P2 31.1 s with Die at 38.1 s, P4, P5, P13 (compiz dropped at the 1 s query timeout), P6 (06 and 08), P7-P10, P3, R1-R4.
- `git diff f37833e 131b643` is only the `g_message` → `g_warning` change on one line (plus the patch's index hash). The common deb has the same hash in both builds.
- The installed binary hash 090638c3… equals the binary in the final deb.
- P11 and P12 are honestly marked untested.

**4. Changelog**
- `6.4.2-1+unity9` sorts after `+unity8`, which is the newest version in the aptly pool.
- The trailer is UTC (`Tue, 01 Dec 2026 19:18:32 +0000`).

## Notes
1. **Possible assert before RUNNING (not tested):** a terminate before RUNNING leaves `logout_type = NONE`. If `end_phase` ran again in EXIT before the main loop returns (for example a phase timeout or a client exit dispatched in the same main-loop round), `csm_manager_quit` would reach `g_assert_not_reached` (:526). The window is narrow, and the design copied this from `on_name_lost`, which has the same pattern. Setting `logout_type = LOGOUT` there would close it.
2. **The "no Cancelling" checks prove nothing:** in P7 and P8 that message is `g_debug` (:1147), which the default log level does not show. The real evidence is that `IsSessionRunning` stays false and the manager stays alive.
3. **P9 ran in one order only:** the design asked for SIGTERM → terminate-session and the reverse. Only the first was run, and the README does not list the reverse as untested.
4. **P6 "before X went away" is inferred:** log 08 has no X-exit timestamp, so the order comes from the other events, not a recorded line.
5. **R4 ".text identical" is not recorded in the card.** I checked it myself: the `.text` of `/srv/build/B-1017-003/u9/cinnamon-session-binary.unstripped` and of the final deb's binary are both b66a992d….
6. **Timing labels are slightly off:**
   - The "gone in N s" figures run 0.1-0.2 s longer than the difference of the bracketed times, because `wait_end` starts counting before the command is sent.
   - Log 15 says the return was "35 s after Logout(1)"; it was actually 37.3 s.
7. **Changelog wording is broader than C4:** "nothing turns that into a reboot or shutdown afterwards" goes further than C4's narrowed claim. A request logind has already accepted still reboots, and a click on Unity's stale dialog makes Unity call logind itself. The patch header uses the narrowed wording correctly.
8. **Regression coverage is one case:** the "unchanged" row re-runs only UNITY-20261017-003 logs/06 (Logout(1) with an app inhibitor), not RequestShutdown, RequestReboot or a refusing client.
9. **Uninitialised fields, harmless:** `do_phase_query_end_session` leaves the new `ClientEndSessionData` fields uninitialised, but nothing on that path reads them.
