# UNITY-20261215-004 design: keep a Return that comes before the first results

Scope (C, 2026-12-18): fix only (b), the Return lost during a slow first search. (a), Super before Unity has started,
is recorded as a session-startup limit (README section 2, and b4's 10 s window as a separate startup observation). No
code before Design Challenger APPROVE.

## Invariant

A Return in the dash search bar launches the first result of the search for the text the user typed in the scope
that was active. It launches nothing else. If those results do not exist yet, the Return is kept until they arrive,
but only while the user is still waiting:
- no further input;
- the dash is still open;
- the same scope and text;
- inside a deadline.

If any of these fails, the Return is dropped, as it is today. A Return made while results are already present behaves
exactly as upstream: at once, or after upstream's 300 ms wait.

## Change (dash/DashView.cpp, .h; dash/ScopeView.cpp, .h)

1. **`ScopeView::ActivateFirst()` returns `bool`**: true if it activated a result, false if there was none.
   - Today it returns void and does nothing on empty results.
   - Its only caller is DashView: `git grep ActivateFirst` finds ScopeView and DashView. `LockScreenPanel::ActivateFirst`
     and `PanelView::ActivateFirstSensitive` are unrelated functions.
   - It stays virtual, with the same name and arguments.

2. **DashView remembers the search in flight.** `OnLiveSearchReached` records
   `pending_search_ = {scope id, search string}` when `PerformSearch` returns true. `OnScopeSearchFinished` clears it
   for the matching scope and string.

3. **A pending activation binds to that search** (C's point 2). `activate_on_finish_` becomes a struct
   `PendingActivation { std::string scope_id; std::string search; }`, empty when nothing is pending. It is set:
   - in `OnEntryActivated`, when the 300 ms window or the debounce is running (as today);
   - in `OnEntryActivated` or in the 300 ms timer, when `ActivateFirst()` returns false and `pending_search_` equals
     (active scope, current text). This is the new case.

   It is set only from a Return, never from anything else.

4. **Activation only from that search.** `OnScopeSearchFinished(scope_id, search_string, err)` activates only if the
   pending activation equals (scope_id, search_string), the scope is still the active one, and `!err`. In every other
   case the pending activation stays as it is: a finished search for other text, another scope, or an error. Only a
   match activates.

   Today's `search_string == search_bar_->search_string` check stays.

5. **Deadline.** When the new case arms, a `glib::Timeout` (`MAX_PENDING_ACTIVATION_TIMEOUT`) starts, counted from
   the Return. When it fires, it drops the pending activation. It does not activate.
   - The value is for the DC. The first searches measured took 0.54, 2.55 and 3.40 s (README section 1).
   - C asks the DC to weigh about 5 s against the stale-launch risk of LP #1154364.
   - My proposal: 5 s. It covers every measured case, with margin for a slower boot than b3. The cancellation rules
     in point 6 mean a late launch can only happen while the user has done nothing else and the dash is still open.

6. **Cancellation on any further user input** (C's point 1). A pending activation (point 3) and its deadline are
   dropped:
   - on any key press that reaches the dash. `DashView::FindKeyFocusArea` is called for each key press before the
     search bar handles it, so the cancel runs before a new Return re-arms. A second Return therefore restarts the
     wait for the current text instead of stacking;
   - on a mouse button press in the dash: `FindAreaUnderMouse` with a press event type. Motion is ignored;
   - on a text change: `OnSearchChanged`, as today;
   - on a scope or lens switch: `OnScopeBarActivated`;
   - on dash close: `AboutToHide`;
   - on preview open: a result activated by the user through `OnResultActivated`.

   The Verifier checks that the pending activation itself (point 4) does not cancel its own launch on its way through
   `OnResultActivated`.

7. **Feedback** (C's point 3).
   - The search bar spinner already turns while a search is in flight, and stops at `SetSearchFinished`. It is visible
     in shots/b1-pre.png. So the user sees that the dash is still working while a Return is pending.
   - Changing the spinner or adding a "launching…" hint would be new UI with new translated strings. That is not
     cheap, and not proposed.

8. **Unchanged.**
   - With results present: `ActivateFirst()` returns true, and the behaviour is exactly today's, both the immediate
     path and the 300 ms path.
   - The 300 ms constant, the 40 ms debounce, and `SearchBar` are not touched.
   - The HUD has its own `HudView`/`HudController` and does not use DashView or ScopeView activation. It is in the
     regression list anyway (C's point 5).

## Tests

Unit tests in `tests/test_dash_view.cpp`, if the dash view can be built with a mocked scope there. Otherwise in a
new test with a mock ScopeView. Each mutation should fail its test:

| case | expectation |
|---|---|
| Return with no results, search in flight, then the search finishes | one activation of the first result |
| the same, but the text changes before it finishes | no activation |
| the same, but the deadline passes first | no activation, even when the search finishes later |
| the same, but another key, a mouse press, a scope switch or a close comes first | no activation |
| a finished search for other text or another scope | no activation from it; the pending activation stays for its own search |
| results present at Return | activation at once, or via the 300 ms path, as today |

Mutations for the Verifier (C's point 4):
- pending + finish → launch;
- pending + text change → no launch;
- pending + deadline → no launch;
- results present → unchanged 300 ms behaviour.

## Target checks (after the build; regression scope, C's point 5)

On target2 from Clean-2 with the candidate build, on cold boots:
- the first search after login with Return at 0.2 s launches. That is the b1/b2 case; also on a slow boot, if one
  occurs;
- the control with Return at 6 s still launches;
- on a warm session:
  - Return with results launches the first result at once;
  - fast typing then Return launches the result for the full text, not a stale one;
  - Escape and close with a pending Return launch nothing afterwards;
  - a scope switch with a pending Return launches nothing;
- the HUD (Alt): query and Return run the action as before;
- the deadline: hold the Applications scope back so the first search outlasts the deadline, and check that nothing
  launches after it. Method for the DC; for example, stop the scope daemon's start with a systemd user drop-in for the
  first search only. Passive observation otherwise.

## Risks

- A launch up to the deadline after the Return. It is bounded and cancelled by any input. Within the deadline it
  launches the first result of exactly the typed text, which is what the user asked for.
- The `ActivateFirst()` signature change: a subclass or mock overriding it must change too. In tree that is ScopeView
  only, plus any test mocks; the build shows it.
