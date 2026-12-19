# UNITY-20261215-004 Design Challenger, round 1 (2026-12-18)

Reviewed: DESIGN.md at f4ec0f6, card README, logs, source at aca5c04.

REVISE

The layer and root cause are right. The deadline and the `bool` change are fine. Six parts of the state machine need tightening before coding, and the test plan's assumptions are wrong in three places.

**What holds (no change needed)**

1. **Root cause.** It matches the code at aca5c04 `dash/DashView.cpp`. After the 300 ms timer fires, `activate_delay_` is reset, so a later Return takes the immediate path. There `ScopeView::ActivateFirst()` finds `results->count()==0` and returns silently. b1 and b2 (Return 0.367 s and 0.302 s after the `xterm` Search call, reply at +0.177 s and +2.251 s) fit that path exactly.
2. **Layer.** DashView already owns `activate_on_finish_`, the 300 ms timer and `OnScopeSearchFinished`. UnityCore `Scope` knows nothing about Return. `SearchBar` only owns the debounce. ScopeView could hold the state, but that would split it from the timer. The layer is correct.
3. **ABI.** None at stake.
   - `dash-lib` is `add_library(dash-lib STATIC ...)` and is not installed.
   - `libunity-core-6.0-dev` ships only `usr/include/`, populated from UnityCore.
   - No test subclass overrides `ActivateFirst` (FakeScopeView in `tests/test_scope_view.cpp` does not).
   - `bool ActivateFirst()` is acceptable. Checking `scope()->results()->count()` would be weaker, because `ActivateFirst` can also no-op with count>0 (empty category views, empty URI).
4. **Deadline.** 5 s counted from Return is acceptable. Counting from Return is the right measure of what the user experiences. The largest measured gap after Return was 2.25 s (b2), so 5 s leaves margin. That is only acceptable together with cancel-on-input, the spinner, and points 5–7 below.
5. **Feedback.** The existing search bar spinner is enough. Agreed that new UI or strings are not cheap.

**What must change**

6. **Key cancellation is not correct as written.**
   - The first parameter of `FindKeyFocusArea` is the nux event type: the code tests `key_symbol == nux::NUX_KEYDOWN`. So the function is also reached for key releases.
   - As specified, the release of the arming Return (about 50–100 ms later) would cancel the Return it just armed.
   - **Change:** cancel only on `NUX_KEYDOWN`.
   - **Change:** exempt `NUX_VK_ENTER` / `NUX_KP_ENTER` from cancelling. `OnEntryActivated` replaces the pending activation and restarts the deadline itself, so the fix no longer depends on whether nux calls `FindKeyFocusArea` before or after the entry emits `activated`. That order is not verifiable from this tree (nux source absent) and must not be load-bearing.
   - **Change:** state the policy for modifier-only presses. Recommendation: ignore Shift/Ctrl/Alt/Super/ISO_Level3/lock keysyms. Alt-tap and Super already close the dash through `AboutToHide`.
   - A held Return (auto-repeat) then just re-arms; say so.
   - IME: keys consumed by an ibus pre-edit may never reach DashView. Text committed from pre-edit cancels through `OnSearchChanged`. That is acceptable; state it.
7. **Mouse cancellation.** `FindAreaUnderMouse` is called for every mouse event type, motion and enter/leave included, and possibly more than once per event.
   - **Change:** cancel on `NUX_MOUSE_PRESSED`, `NUX_MOUSE_DOUBLECLICK` and `NUX_MOUSE_WHEEL`. Scrolling counts as input under C's "any further input". Never cancel on motion.
   - The cancel must be idempotent.
8. **Drop the `OnResultActivated` cancel.**
   - It is redundant: a user click is already a mouse press, and a keyboard activation of a focused result is already a key-down.
   - It is risky: the pending activation's own `ActivateFirst` goes `ResultView::Activate` → `ScopeView::result_activated` → `DashView::OnResultActivated` synchronously.
   - **Rule in every path:** clear the pending struct and its deadline before calling `ActivateFirst()`.
9. **The finish rule needs to be explicit.**
   - On a matching `(scope_id, search_string)` with `!err`: clear, then `ActivateFirst()`. If that returns false, drop the activation and never re-arm.
   - On a matching search with `err`: drop. Keeping it until the deadline changes today's `activate_on_finish_` behaviour for no gain.
   - A non-matching finish leaves the pending activation untouched, as designed. Keep the existing `search_string == search_bar_->search_string` check.
10. **One deadline timer.**
    - Start it in `OnEntryActivated` whenever a pending activation is set, the existing 300 ms/debounce path included.
    - The 300 ms timer callback must also check the binding (active scope and text) before `ActivateFirst()`. Today it would activate in a scope switched to within 300 ms.
11. **`pending_search_` lifetime.**
    - Overwrite it on every `PerformSearch`.
    - Cancelled searches never call back (`UnityCore/ScopeProxy.cpp:148` returns on `G_IO_ERROR_CANCELLED`).
    - ScopeView's reconnect search (`PerformSearch(search_string_, nullptr)`, `ScopeView.cpp:187`) cancels the dash's search without telling DashView.
    - Both cases rely on the deadline to drop the activation. State this as intended.
12. **Make the invariant honest about partial or stale results.**
    - If any results are in the model at Return (partial home-scope results, e.g. LocalFiles in b2 replied at +0.21 s while Applications came at +2.24 s), `ActivateFirst()` returns true and activates what is there. That is upstream semantics; LP #1154364 is untouched.
    - "Launches nothing else" is therefore only true for the empty-model case. Reword it.
    - Activating the first displayed result when the final results do not lead with the expected app is upstream semantics and acceptable.
13. **Close/reopen is a behaviour change worth recording.**
    - Today `AboutToHide` does not clear `activate_on_finish_`, and `AboutToShow` calls `ForceLiveSearch()` with the same text. So an old pending Return can launch after a reopen.
    - The `AboutToHide` cancel fixes this for the existing path too. Record it as intended, and treat it as a reason to keep the existing flag inside the bound struct.
14. **Tests.**
    - The file is `tests/test_dashview.cpp`, not `test_dash_view.cpp`. It has a usable harness (`MockDashView`, `MockApplicationStarter`, `MockGSettingsScopes`).
    - `MockScopeProxy::Search` in `tests/test_mock_scope.h` completes the search by itself on idle, and its idle returns `true`, so it repeats. A test-local proxy that holds the callback and has a settable result count is needed.
    - The deadline constant must be overridable for tests.
    - `debian/rules` sets `-DENABLE_UNIT_TESTS=OFF`, so the package build will not run these tests. The design must say how the Verifier builds and runs them (`-DENABLE_UNIT_TESTS=ON`, `make check-headless` under xvfb). If that is not feasible, the four mutations must be checked on target.
15. **Verify on target, not in unit tests.**
    - That the scope's Search reply arrives only after the results model has synced. Activation at finish depends on it; this belongs to libunity, which is not in the tree.
    - The nux event order from point 6.
    - The b1/b2 replay (Return at 0.2 s launches) proves both together. The plan already has it; mark it as covering these two points.
16. **Add to the regression list:**
    - Return in the commands scope (Alt+F2);
    - arrow keys to a result, then Return;
    - Return held down (auto-repeat) with results present (no change in the number of launches);
    - Ctrl+Tab and Super+A scope switches while a Return is pending;
    - an IME pre-edit committed with Return;
    - a search that finishes with zero results (e.g. `xtermzz`), then Return: nothing launches, now or later;
    - a modifier-only press while a Return is pending, matching whichever policy point 6 picks.
