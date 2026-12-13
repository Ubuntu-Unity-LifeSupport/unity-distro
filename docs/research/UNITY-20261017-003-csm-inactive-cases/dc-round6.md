# Design Challenger, round 6 (2026-12-12)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 6, dc-round1-5.md, the logs, the patched +unity11 tree and Unity +unity18's source.

VERDICT: APPROVE

Round 6 fixes both of round 5's blocking findings. Notes 3–9 are answered, apart from one gap in note 4 (condition 3). I found no defect that needs a design decision. The conditions below are rules to apply in code; they don't need a round 7. Line numbers are from the +unity11 tree.

**Round 5 findings, checked against round 6**

- **B1 (settle timer stuck UNSETTLED): closed.** Only a presence change and finalize remove the timer (DESIGN:89-91). The callback zeroes its id first (:81-82). `end_phase`/cancel clear only `query_deferred` (:136-138). T16 is added. This holds because `start_phase` (csm-manager.c:1650-1653) and `end_phase` (:549-552) touch only `query_timeout_id`.
- **B2 (the settle timer decided without a condition): closed.** It now re-decides only if deferred, the grace is pending, or the shell's dialog is open (DESIGN:82-85). `query_grace_used` is reset per query (:1621), so `query_grace_used && query_timeout_id` means exactly "grace pending". T13 is extended.
- **3 (owner handover): closed, with condition 4.** The proxy has `DO_NOT_LOAD_PROPERTIES` (:2993-2995). On a direct handover GDBusProxy updates `g-name-owner` and notifies at once.
- **4 (last-client exit): partly closed.** The QUERY-only rule and LOGOUT for dialog requests are in (DESIGN:164-168). Condition 3 covers the gap.
- **5, 6, 7, 8: closed** (DESIGN:59-60, 76-77, 92-95, 212-217, 230-232, 272, 284).

**Conditions**

1. **`deciding` must be a depth counter, or be set only at the outer entry points.**
   - The three guarded functions call each other: `_on_query_end_session_timeout` → `query_end_session_complete` (:1590) → `end_session_or_report_inhibitors` (:1490).
   - With a plain boolean, the inner function clears the flag on return while the outer one is still deciding.
   - Also state that the gate's `Can*` calls and `refresh_presence` are plain synchronous calls with no nested main loop. That is the only reason presence cannot change inside a decision except through the refresh.

2. **The guard may suppress only the `query_reevaluate` call, not the timer bookkeeping.**
   - DESIGN:93-95 says a guarded change "only records the new state".
   - The handler must still remove the settle timer on a change to ABSENT, and arm it on a change to present.
   - Otherwise the round-5 failure comes back: UNSETTLED with no timer, and a deferred query nothing re-runs.
   - Write down the invariant "UNSETTLED ⇔ `settle_timeout_id != 0`" and check it with `g_warn_if_fail` in the handler and in the settle callback.

3. **The last-client predicate is too narrow.**
   - DESIGN:166 forces LOGOUT only for `shell_dialog_wanted || shell_dialog_open`.
   - Take an external RequestShutdown, ABSENT, with a logout inhibitor from a non-client `Inhibit` caller. Client inhibitors go away in `_disconnect_client` (:2538-2540); non-client ones stay.
   - Patch C's branch 3 would cancel that request. The last-client path would instead ask the gate and, on "yes", power off past the inhibitor.
   - **Required:** force LOGOUT when `shell_dialog_wanted || shell_dialog_open || csm_manager_is_logout_inhibited()`, which is exactly the set branch 3 would cancel. Ask the gate only otherwise.

4. **Read the recorded owner from the proxy cache.**
   - After a successful Open, take it from `g_dbus_proxy_get_name_owner(shell_dialog_proxy)`, not from a fresh `GetNameOwner` call.
   - GDBusProxy sends Open to its cached unique name, and a handover during the synchronous Open is still queued. A fresh query would return the new owner and the change would be missed.
   - If the cached owner is NULL when Open returns, treat the Open as failed. A NULL record would make the new owner's first notify cancel a valid dialog.

5. **Timer granularity, for T13.**
   - The 1 s query timer uses `g_timeout_add_seconds` (:1623). GLib rounds that expiry to a whole second, so it can fire about 0.75 s after the request.
   - Use `g_timeout_add(3000)` for the settle timer, so the 3 s margin over Unity's 1.2 s lock lag is exact.
   - T13's 2.5-3 s run should pass when no "Not responding" inhibitor appears before the query timer's own callback (trace). It should not require a wall-clock 1 s.

**Checked and fine**

- **Settle callback walk-through.** A request at 2.9 s: the timer fires with nothing deferred, so the 1 s timer decides. A user back during the grace: the grace fires in UNSETTLED (with or without `query_clients`), which defers, and the settle timer re-runs it. Back and gone again: the change to ABSENT re-runs a deferred query, and an unused grace still starts.
- **XSMP disconnects** arrive from IO watches on the main loop (csm-xsmp-client.c:83-96), never synchronously inside a decision. So the last-client exit cannot nest inside one.
- **Owner escape vs Unity's restart.** compiz leaving as a client calls no decision (:3080-3091, `_disconnect_client`), so no Open is aimed at the dying owner before the escape fires.

**Answer to the question**

The `deciding` guard is enough. A presence change during a decision should be recorded, not followed by an idle re-run, provided conditions 1 and 2 are applied.

- **Only one presence change can happen inside a decision:** the `csm_system_refresh_presence()` that the Open-failure branch makes. Synchronous D-Bus calls do not run the main context where logind's signals are queued, and XSMP disconnects come from IO watches.
- **That refresh can't strand a query:**
  - It happens only in SETTLED, after the Open fails.
  - The branch then reads the fresh state and either cancels or calls `launch_gtk_dialog`. Both normally leave QUERY (`launch_gtk_dialog` cancels at :4255-4258).
  - So no deferred or open-dialog query is left waiting on a re-run.
- **A deferred query always has a timer behind it.** `query_deferred` is set only in UNSETTLED, and by condition 2 the settle timer is then pending. The change to ABSENT (re-run when deferred) and the settle callback (re-run when deferred, grace pending or dialog open) cover every way out.
- **An idle re-run would make things worse.** It would add another source that `end_phase`/cancel must remove, and it could decide twice: an idle re-run and the 1 s or settle timer firing in the same iteration.
- **Signals queued during the Open** are replayed after the refresh, which briefly moves the cached presence through older values. Today they arrive only after the phase has left QUERY, so they do no harm, and the final state is correct.
- **One cheap check to add:** at the outermost exit of `deciding`, if a change was recorded and the phase is still QUERY_END_SESSION with `query_deferred` or `shell_dialog_open` set, log a `g_warning`. That flags any future path that breaks the invariant, without scheduling anything.
