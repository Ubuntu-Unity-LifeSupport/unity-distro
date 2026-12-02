# Design Challenger: quick check of the 2e3bd31 delta (2026-12-01)

VERDICT: APPROVE

**1. Is the one-line change correct and sufficient?** Yes. I read it in a scratch copy with the series applied (`/tmp/claude-1000/-home-claude/b7902aab-1709-4ec2-8775-3ae2d48a2d1f/scratchpad/dc6/cinnamon-session`).
- **The new line** is at csm-manager.c:3335, `logout_type = CSM_MANAGER_LOGOUT_LOGOUT;`. It comes before `csm_manager_set_phase (EXIT)` and `csm_quit ()` at 3336–3337.
- **`csm_manager_set_phase`** (csm-manager.c:4534) only assigns the phase. It does not start the phase, so `do_phase_exit` does not run and the order of the new line against it does not matter.
- **The path the fix covers:** a phase timer left over from startup can fire before the main loop returns. That runs `on_phase_timeout` (csm-manager.c:689), whose EXIT case is a no-op (csm-manager.c:718), then `end_phase`, whose EXIT case (csm-manager.c:581–583) calls `csm_manager_quit`. A client disconnecting in EXIT reaches the same place. Before 2e3bd31, `logout_type` was still `CSM_MANAGER_LOGOUT_NONE` (enum value 0, csm-manager.c:103) during startup, so the switch at csm-manager.c:504 hit `g_assert_not_reached`. It now takes the LOGOUT branch at csm-manager.c:505–506.
- **What `csm_manager_quit` then does** is harmless:
  - `quit_requested` (csm-manager.c:498–500) makes it run once.
  - `csm_store_clear (inhibitors)` does no harm.
  - `csm_quit` (main.c:58) only calls `g_main_loop_quit`, so calling it twice is fine.
- **No other field is needed.**
  - `csm_manager_quit` reads only `quit_requested`, `inhibitors`, `logout_type` and `system`, and the LOGOUT branch never touches `system`.
  - The EXIT branches of `end_phase` and `on_phase_timeout` read nothing else.
  - `logout_mode` matters only on the query and end-session paths, which this branch skips.
  - `app_event_during_startup` (csm-manager.c:600) returns early when the phase is not before APPLICATION, so it cannot re-enter here.
- **Matches the design:** this is the "before RUNNING … csm_quit" row with C5's phase order, plus the type the QUERY_END_SESSION and END_SESSION rows already set (csm-manager.c:3311, 3326).
- **Changelog:** the narrower wording ("no longer asks logind to reboot or power off") is accurate and only changes text.

**2. `on_name_lost`: recommend a separate backlog item, not +unity9.**
- **Same latent pattern:** main.c:92–94 sets EXIT and calls `csm_quit` without setting `logout_type`. If the name is lost while RUNNING, `logout_type` is NONE (initial value, or reset at csm-manager.c:1168), so a phase timer or client disconnect in EXIT before the loop returns would reach the same assert.
- **Why not fold it in:**
  - It is a different trigger (losing the bus name or the connection), unrelated to UNITY-20261129-001 and not in DESIGN.md's terminate table.
  - main.c cannot set `logout_type`, so the fix needs new manager API or a call to `csm_manager_terminate`. That would change behaviour on that path (a forced logout instead of an immediate quit) and needs its own design.
  - It would reopen design and verification for +unity9 part 1, which has a Verifier PASS.
  - The pattern comes from upstream, and nobody has reported it causing a problem.
- **Suggested follow-up:** a separate item, with its ID from C, scoped as "`on_name_lost` → EXIT with `logout_type` NONE can reach `g_assert_not_reached` in `csm_manager_quit`". The likely fix is a small exported helper, for example `csm_manager_quit_now ()` setting LOGOUT, EXIT and `csm_quit`. Both the default branch at csm-manager.c:3334–3337 and main.c:92–94 could then use it.

I made no edits, commits or builds and contacted no one. The only thing written was the scratch copy above.
