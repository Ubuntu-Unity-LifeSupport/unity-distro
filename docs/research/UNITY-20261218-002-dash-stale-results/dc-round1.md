# UNITY-20261218-002 Design Challenger, round 1 (2026-12-19)

Reviewed: DESIGN.md revision 1, README.md sections 1-4 and logs/, unity/resolute a5c6572d (+unity23), the
UNITY-20261215-004 design record, and the libunity and unity-scope-home sources.

**REVISE.** The DC's preferred outcome is to record this as a known limit (DEFERRED), with no code change until the
natural trigger is shown on a default session. Option B as written also has a regression (finding 3). If the task went
ahead, B would be acceptable only with conditions 3 to 5.

1. **Invariant and history.** The invariant is right, and wrong app is worse than too late. But the cost-benefit
   fails on the evidence:
   - all 4 valid natural runs launched the right app;
   - the wrong launch came only after the loader was stopped and its start delayed;
   - LP #749428's duplicates are from 2011 and the old lens setup.

   B changes the 300 ms path for every Return, to fix something not seen to happen.
2. **Why the loader did not idle-exit.**
   - libunity's exit timer is armed after a Search. When idle, the scope gives up its name, then quits 30 s later.
   - The loader takes the larger of the scope's `Timeout` keys, and a negative value disables the exit for good
     (unity-scope-dbus-impl.vala:29-38; unity-scope-loader.vala:97-98).
   - Next step: read the installed scope files for `Timeout=`.
3. **B breaks a search that finishes without changing the model.** This is the w1 path:
   - the dash reopens with the same text, and libunity answers the same query at once without a flush;
   - the flag stays false while `search_in_flight_` is already cleared;
   - B would wait for a finish that has already happened, and the Return would be lost after 10 s.

   Condition: rows count as current when the current text's search has finished without error, or when the model has
   changed since its PerformSearch. Pend only while `search_in_flight_ == CurrentSearch()`.
4. **The marker.**
   - On a new query the aggregator cancels the old search and clears its model straight away, so the new search's
     first flush removes all old rows. The leftover risk (rows of an earlier prefix) is acceptable.
   - A row-set comparison is rejected: narrower queries only remove rows, and the URI is not a unique key.
   - Condition: set the flag in the `result_added`/`result_removed` handlers, before the early return at
     ScopeView.cpp:704-707, and not from the replay loop in SetupResults (395-396). Reset it only in PerformSearch.
5. **Error path.** Condition: a search that finishes with an error drops the pending Return. It does not fall back to
   stale rows.
6. Keep 10 s. Leave option C out: a held or auto-repeated Return would launch the stale row.
7. **Tests, if the task goes ahead:**
   - new cases: same-text reopen, reconnect replay, a narrower search with removals only, and the error path;
   - mutations of each;
   - the full UNITY-20261215-004 regression list.
8. **The test-only condition (w6/w7)** proves the mechanism and can serve as a regression test. It is not evidence of
   user impact.

## Owner's follow-up on finding 2 (logs/20)

The installed `/usr/share/unity/scopes/applications/applications.scope` (package unity-lens-applications) has
`Timeout=-1`. By libunity's rule, a negative value disables the idle exit for good, so the Applications scope loader
never exits on idle in a default session. This matches the 20 minute watch.

The natural trigger therefore needs the Applications scope to start again by some other way, while rows are on screen:
a crash, or a kill. On a cold boot the home page has no rows yet, and +unity23's wait applies (c1, c2).
