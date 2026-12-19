# UNITY-20261215-004 Design Challenger, round 2 (2026-12-18)

Reviewed: DESIGN.md revision 2 at 54f252e, dc-round1.md, card README, source at aca5c04.

APPROVE

All 16 round-1 points are addressed, and I found no blocker in revision 2. I checked it against aca5c04 (`DashView.cpp/.h`, `ScopeView.cpp`, `SearchBar.cpp`, `ScopeBar.cpp`, `ScopeProxy.cpp`, `tests/test_dashview.cpp`, `tests/test_mock_scope.h`, `tests/CMakeLists.txt`). Points 1–5 are unchanged and still hold. Points 6–16 are resolved. Six conditions follow; they are for the implementation and the Verifier, not blockers.

**What I verified**

1. **Binding.** `ScopeView::PerformSearch` calls back with `scope_->id()`. `OnScopeSearchFinished` maps that id through `scope_views_` and compares the view with `active_scope_view_`, and `scope_views_` is keyed by the same id. So binding to `active_scope_view_->scope()->id()` plus `search_bar_->search_string` is consistent with how the finish arrives.
   - A `pending_search_` left behind for an inactive scope can never match. Switching back always goes through `OnScopeBarActivated` → `ForceLiveSearch`, which runs a new `PerformSearch` and overwrites it.
2. **Cancel points exist and are reached as described.**
   - `FindKeyFocusArea(key_symbol=event type, x11_key_code=keysym, …)` already tests `key_symbol == NUX_KEYDOWN`, and `NUX_VK_ENTER`/`NUX_KP_ENTER` are in its switch.
   - `FindAreaUnderMouse` receives `event_type`.
   - `OnScopeBarActivated` is reached for Ctrl+Tab (`ActivateNext/Previous`), Super+A (`scope_bar_->Activate`, line 1057) and a scope-bar click. `ScopeBar::SetActive` emits only on a real change, but AboutToHide cancels first, so that does not matter.
   - `AboutToHide` is called from `Controller::HideDash`.
3. **Programmatic text changes.**
   - `ForceLiveSearch` (AboutToShow, scope switch) does not emit `search_changed`. It only restarts the 40 ms debounce, so `in_live_search` is true and `OnLiveSearchReached` overwrites `pending_search_` and restarts the 300 ms timer. Both callers are already behind the AboutToHide and scope-switch cancels.
   - `set_search_string` (scope switch, Escape, neko, the PERFORM_SEARCH reply) goes through `text_changed` → `OnSearchChanged`, so it cancels.
   - None of these can drop or wrongly keep a Return the user still expects.
4. **One deadline timer, re-armed from the 300 ms path, is coherent.**
   - A `pending_search_` mismatch at the 300 ms timer can only follow a finish (which has already handled the activation) or a cancelled search (which only the deadline will drop).
   - Re-arming fixes the lost path for "Return within 300 ms" exactly.

**Conditions**

1. **Remaining deadline.** "Clear the deadline before `ActivateFirst()`", then "re-set with the remaining deadline", only works if the time of the Return is stored (monotonic) and the deadline is rebuilt from it, or dropped if it has already passed. Do not restart it at 5 s.
2. **Wording of the invariant (a gap DC 12 did not cover).** Take a Return inside the 300 ms window with an empty model. If partial results arrive before the timer fires (b2 had LocalFiles results well before Applications), the timer activates them; it does not wait for the finish. This is upstream semantics, but the second invariant bullet ("kept until the search … finishes") reads as if it waits. Reword it.
3. **Unit tests.** The harness is feasible:
   - `add_unity_test(dashview)` gives a headless gtest target.
   - Scopes can be injected by overriding `CreateScope`.
   - `scope_bar_->Activate` sets the active scope.

   Three gaps:
   - `search_bar_` and the handlers are `private` in `DashView.h`, so the test needs `protected` access or a friend. State this as an intended test-only header change.
   - `MockScopeProxy` never sets the `results` property, so `ActivateFirst` would dereference null. The test proxy must supply a results model whose rows carry `application://` URIs (so the fallback path activates), and count `Activate` calls.
   - Add explicit rows for both lost paths: Return inside the 300 ms window with the finish after it, and Return after 300 ms. Add a matching mutation: drop the 300 ms re-arm → a test must fail.
4. **Cancel placement.** Put the key and mouse cancels at the very top of `FindKeyFocusArea` and `FindAreaUnderMouse`. Below that point there are early returns (PageUp/Down, the close key, preview, `overlay_window_buttons_`) that would skip a cancel placed later.
5. **On target, prove the key and mouse cancels are actually delivered by nux.** Every warm-session cancel listed (Escape, close, Ctrl+Tab, Super+A) also cancels by another path. Add two checks with a Return pending:
   - an arrow key or Tab, then the finish → nothing launches;
   - a click on a partial result (b2 shows partials arrive before the finish) → exactly one launch, not two.
6. **The deadline run can pass without testing anything.** `PROXY_CONNECT_TIMEOUT` is 2000 ms, and the home scope may reply early without Applications results. Then "nothing launched" says nothing about the deadline. The Verifier must show from the dbus-monitor timeline that the home `Search("xterm")` reply came more than 5 s after Return, with results. It must also confirm that the drop-in, or the `~/.local/share/dbus-1/services` override, actually took effect on that bus.

**Minor**

- The IME note: `FindKeyFocusArea` does run during pre-edit (it routes to the entry on `im_preedit`), so a key-down during pre-edit cancels. The outcome is the same and acceptable; fix the wording.
