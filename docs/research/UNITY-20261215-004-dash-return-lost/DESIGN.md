# UNITY-20261215-004 design: keep a Return that comes before the first results

Scope (C, 2026-12-18): fix only (b), the Return lost during a slow first search. (a), Super before Unity has started,
is recorded as a session-startup limit (README section 2, and b4's 10 s window as a separate startup observation). No
code before Design Challenger APPROVE.

Revision 2 addresses dc-round1.md (REVISE). Each change carries its DC point number as "DC n".

## Invariant

A Return in the dash search bar activates what `ScopeView::ActivateFirst()` finds for the text typed in the active
scope.

- **When results are already in the model at the Return, nothing changes.** The Return activates the first displayed
  result at once, or through upstream's 300 ms wait. That includes partial results from a scope that has replied
  while others have not, and stale results from an earlier text. This is upstream semantics; LP #1154364 is not
  touched by this change (DC 12).
- **When the model is empty** (the new case), the Return is kept until the search for exactly that text in exactly
  that scope finishes, and then activates its first result. It is kept only while the user is still waiting:
  - no further input;
  - the dash still open;
  - the same scope and text;
  - inside a 10 s deadline (revision 4).
- If any of these fails, nothing is launched, now or later.
- Activating the first displayed result, even when it is not the expected application, is upstream semantics
  (DC 12).

## Change (dash/DashView.cpp, .h; dash/ScopeView.cpp, .h)

1. **`ScopeView::ActivateFirst()` returns `bool`**: true if it activated a result, false if not.
   - It returns false for an empty model, empty category views, or a result with no URI. So it is a stronger test
     than `results()->count()` (DC 3).
   - ScopeView lives in `dash-lib`, a static library that is not installed. `libunity-core-6.0-dev` ships only
     UnityCore headers, and no test overrides `ActivateFirst`. No API or ABI is at stake (DC 3).

2. **`pending_search_ = {scope id, text}`.**
   - `OnLiveSearchReached` overwrites it on every `PerformSearch` that returns true.
   - `OnScopeSearchFinished` clears it for the matching scope and text.
   - A cancelled search never calls back (`ScopeProxy.cpp:148`). Neither does ScopeView's reconnect search
     (`ScopeView.cpp:187`, callback nullptr). In both cases a pending activation is dropped by the deadline. That is
     intended (DC 11).

3. **The pending activation** replaces `bool activate_on_finish_` with `PendingActivation { scope_id; text; }` and one
   deadline timer.
   - It is set only from `OnEntryActivated`, in two cases:
     - the existing one: the 300 ms window or the debounce is running;
     - the new one: `ActivateFirst()` returned false and `pending_search_` equals (active scope, current text).
   - Setting it, which is also re-setting it on a second Return, replaces any earlier pending activation and
     restarts the 10 s deadline (DC 10).
   - The existing flag moves into the bound struct, so the close and scope-switch cancels also cover the existing path
     (DC 13).

4. **Activation paths.** Every path clears the pending struct and its deadline before calling `ActivateFirst()`
   (DC 8).
   - **300 ms timer.** If a pending activation exists and equals (active scope, current text): clear it, then call
     `ActivateFirst()`. If that returns false and `pending_search_` still equals the binding, re-set it with the
     remaining deadline; the deadline is not restarted. If the binding no longer matches, drop it. Today the timer
     would activate in a scope switched to within the 300 ms (DC 10).
   - **`OnScopeSearchFinished(scope_id, text, err)`.** The existing `search_string == search_bar_->search_string`
     check stays (DC 9).
     - If the pending activation equals (scope_id, text) and the scope is the active one:
       - with `!err`: clear it, then call `ActivateFirst()`. If that returns false (zero results), nothing; never
         re-arm.
       - with `err`: drop it (DC 9).
     - A finish that does not match leaves the pending activation untouched.

5. **Deadline.** `MAX_PENDING_ACTIVATION_TIMEOUT` = 10000 ms (revision 4; was 5000), counted from the Return. When it fires, it drops the
   activation and never activates.
   - Measured first searches took 0.54, 2.55 and 3.40 s. The largest gap after a Return was 2.25 s, in b2.
   - The value is a static member that tests can override (DC 4, 14).

6. **Cancellation on further user input** (C's point 1; DC 6, 7). All cancels are idempotent: clear the struct and
   reset the timer.
   - **Keys.** In `FindKeyFocusArea`, only when the event type is `NUX_KEYDOWN`. Releases are ignored.
     - `NUX_VK_ENTER` and `NUX_KP_ENTER` are exempt. A Return re-arms itself through `OnEntryActivated`. This way the
       fix does not depend on the order in which nux calls `FindKeyFocusArea` and the entry's `activated`.
     - Modifier-only keysyms are ignored: Shift, Ctrl, Alt, Super, ISO_Level3_Shift, Caps/Num/Scroll Lock. Alt-tap
       and Super close the dash and cancel through `AboutToHide`.
     - A held Return (auto-repeat) re-arms on each repeat. That is harmless: one pending activation, one launch.
     - Keys taken by an IME pre-edit may never reach DashView. Committed text cancels through `OnSearchChanged`.
       That is acceptable.
   - **Mouse.** In `FindAreaUnderMouse`, only for `NUX_MOUSE_PRESSED`, `NUX_MOUSE_DOUBLECLICK` and
     `NUX_MOUSE_WHEEL`. Never on motion, enter or leave.
   - **Text change:** `OnSearchChanged`, as today.
   - **Scope or lens switch:** `OnScopeBarActivated`. That covers Ctrl+Tab, Super+A and a scope-bar click.
   - **Dash close:** `AboutToHide`. Today `activate_on_finish_` survives a close, and `AboutToShow` →
     `ForceLiveSearch()` could then launch after a reopen. The new cancel fixes that too, and it is recorded as an
     intended change (DC 13).
   - No cancel in `OnResultActivated`. It is redundant with the key and mouse cancels, and the pending activation
     reaches it on its own launch (DC 8).

7. **Feedback.** The search bar spinner already turns while a search is in flight (shots/b1-pre.png). New UI or new
   strings would not be cheap, and none are proposed (DC 5).

8. **Unchanged.**
   - With results present at the Return, both today's paths are unchanged.
   - The 300 ms constant, the 40 ms debounce, SearchBar, and the HUD (its own HudView/HudController) are untouched.

## Tests (DC 14)

`tests/test_dashview.cpp` already has a harness (`MockDashView`, `MockApplicationStarter`, `MockGSettingsScopes`).
`MockScopeProxy::Search` completes on its own on idle, and repeats, so the tests add a test-local scope proxy that:
- holds the search callback until the test releases it;
- has a settable result count.
The deadline is overridden to a short value.

| case | expectation |
|---|---|
| empty model, search in flight, Return, then the search finishes with results | exactly one activation |
| the same, then the text changes before the finish | none |
| the same, then the deadline passes, then the finish | none |
| the same, then a key-down (non-Enter, non-modifier), a mouse press, a wheel, a scope switch or AboutToHide | none |
| the same, but a key release or a modifier-only press | still one activation |
| a finish for other text or another scope | none from it; the pending activation stays for its own search |
| finish with err | none, and dropped |
| finish with zero results | none, never re-armed |
| results present at Return (immediate, and within the 300 ms) | as today |

Mutations for the Verifier, each of which must fail a test (C's point 4):
- pending + finish → launch;
- pending + text change → no launch;
- pending + deadline → no launch;
- results present → unchanged 300 ms behaviour.

How they run: `debian/rules` builds with `-DENABLE_UNIT_TESTS=OFF`, so the package build does not run them. The
Verifier builds the source tree in a resolute sbuild chroot with `-DENABLE_UNIT_TESTS=ON` and runs the dash test
binary under xvfb (`xvfb-run`), plus the gtest filter for DashView. If that is not feasible in the chroot, the four
mutations are checked on target instead, each with its own build.

## Target checks (regression scope; C's point 5, DC 15, 16)

On target2 from Clean-2 with the candidate build, on cold boots.

**First search after login:**
- Return at 0.2 s launches. This is the b1/b2 replay. It also proves on target two things that no unit test can:
  - that the scope's Search reply comes only after the results model has synced;
  - the nux key-event order.
  Also on a slow boot, if one occurs.
- The control with Return at 6 s still launches.

**Warm session:**
- Return with results launches the first result at once.
- Fast typing then Return launches the first result, as today.
- Arrow keys to a result, then Return.
- Return held down with results present: the same number of launches as today.
- Return in the commands scope (Alt+F2).
- With a Return pending:
  - Escape;
  - close;
  - reopen;
  - Ctrl+Tab;
  - Super+A;
  - a modifier-only press, which still launches.
  Only the modifier-only press may launch.
- A search that finishes with zero results (`xtermzz`), then Return: nothing launches, now or later.
- An IME pre-edit committed with Return.
- The HUD (Alt): query and Return run the action as before.

**Deadline:** a first search that outlasts 10 s (revision 4) must launch nothing afterwards. Method: delay the Applications scope's
start for one boot with a test-only systemd user drop-in (`ExecStartPre=sleep 8`). If the scope is D-Bus-activated
without a systemd unit, use a test-only copy of its D-Bus service file in `~/.local/share/dbus-1/services` with
`Exec=/bin/sh -c 'sleep 8; exec <original Exec>'`. Either way, Unity itself is not touched.

## Risks

- A launch up to 10 s after the Return. It is bounded, cancelled by any key-down, button or wheel, and it activates
  the first result of the exact text in the exact scope.
- `ActivateFirst()` now returns bool. That is in-tree only, and the build shows any miss.

## DC round 2: APPROVE with conditions (dc-round2.md)

These bind the implementation and the Verifier.

- **C1. Remaining deadline.** Store the monotonic time of the Return. When the 300 ms path re-arms, rebuild the
  deadline from that time, or drop the activation if the time has passed. Never restart it at the full deadline.
- **C2. Invariant wording.** A Return inside the 300 ms window with an empty model does not always wait for the
  finish. If partial results arrive before the timer fires (b2: LocalFiles replied well before Applications), the
  timer activates them. That is upstream semantics. The second invariant bullet applies when the model is still
  empty when the timer fires, or when the Return comes after it.
- **C3. Unit tests.**
  - Test-only access to DashView's private members: `protected` or a friend declaration, stated in the patch.
  - The test scope proxy supplies a results model with `application://` rows and counts `Activate` calls.
  - Explicit rows for both lost paths: Return inside the 300 ms window with the finish after it, and Return after
    300 ms.
  - One more mutation: removing the 300 ms re-arm must fail a test.
- **C4. Cancel placement.** The key and mouse cancels go at the very top of `FindKeyFocusArea` and
  `FindAreaUnderMouse`, before any early return.
- **C5. On target, with a Return pending:**
  - an arrow key or Tab, then the finish: nothing launches;
  - a click on a partial result: exactly one launch.
- **C6. The deadline run must actually test the deadline.** The dbus-monitor timeline must show:
  - the home `Search("xterm")` reply more than 10 s (revision 4) after the Return, and with results;
  - the drop-in or service-file override in effect on that bus.
- **Minor.** `FindKeyFocusArea` also runs during an IME pre-edit, so a key-down there cancels. The outcome is the
  same.

## Amendment (revision 3): the first search before the home scope is connected (target run c3)

**What c3 showed** (logs/56-c3*):
- Unity was ready, but the home scope's channel opened only 0.87 s after the Return.
- The dash's search for the text failed at once with "not connected". `ScopeView::PerformSearch`'s callback then sets
  `search_on_next_connect_` (ScopeView.cpp:860) and reports the error. Point 4 drops a pending activation on a matching
  finish with an error, so the Return was dropped.
- After the connect, ScopeView re-runs the search itself as `PerformSearch(search_string_, nullptr)`
  (ScopeView.cpp:186). With no callback, DashView never hears that it finished.
- The same sequence loses the Return on +unity22. It is the session's first search on a slow start, the case C wants
  covered.

**Change.**
- **(a) ScopeView stores the callback of its last PerformSearch** (`last_search_callback_`), next to `search_string_`.
  - Every PerformSearch with a callback replaces both. The reconnect search passes the stored callback instead of
    nullptr.
  - The stored callback was always registered for `search_string_` in this view's scope, the text the retry
    searches.
- **(b) ScopeView gets `bool SearchWillBeRetried() const`**, which returns `search_on_next_connect_`.
  - The search callback sets that flag, exactly when ScopeView will re-run the search on connect (`err &&
    !scope_connected_`), before it calls DashView's callback.
  - `DashView::OnScopeSearchFinished`: on a matching finish with an error, while
    `active_scope_view_->SearchWillBeRetried()` is true, the pending activation is kept. It still runs under the 5 s
    deadline counted from the Return, and every cancel still applies. Any other error drops it, as before.
  - This is ScopeView's own retry state, not a guess from the error text (C's point 2).

**C's point 1: the stored callback reports only for its own search.** Both safeguards hold:
- **ScopeView side.** The stored callback and `search_string_` are replaced together on every PerformSearch with a
  callback. The reconnect re-runs exactly `search_string_` in the view's own scope (one ScopeView per scope). Either
  the text has not changed since the callback was stored, and the retry is its own search; or a newer PerformSearch
  has replaced both.
- **DashView side, independently.** `OnScopeSearchFinished` activates only if the pending activation equals
  (scope_id, text) of the finish, that scope is the active view, and the text equals the search bar. A finish that
  belongs to an old search or another scope is rejected, as before.

**Lifetime.** The callback is `sigc::mem_fun(DashView, &DashView::OnScopeSearchFinished)`, the same object today's
code already passes into `scope_->Search` for every search.
- DashView owns its ScopeViews (`scope_views_`, `active_scope_view_`, `preview_scope_view_` are its members), so a
  ScopeView holding the callback does not outlive DashView in practice. Nothing else in the tree keeps a ScopeView.
- The reconnect handler is a lambda on `scope_->connected.changed` that captures the ScopeView, as today.
- Lifetime risk is therefore unchanged from today's in-flight search callbacks. The stored callback is dropped when
  the ScopeView is destroyed.

**Side effect** (C's point 3, listed). The retried search now reaches `OnScopeSearchFinished`, which calls
`search_bar_->SetSearchFinished()`. So the search bar spinner now stops after a reconnect retry. Today it keeps
spinning until the next search.

**Tests** (C's point 4):
- an error with `SearchWillBeRetried()` true, then the retry's finish with results: one activation;
- an error with `SearchWillBeRetried()` false: dropped.
The test ScopeView overrides `SearchWillBeRetried`, which is made virtual for the test seam.

Mutations:
- keep nullptr in the reconnect search: needs a ScopeView-level test, so this one is checked on target (c-run
  replay);
- ignore `SearchWillBeRetried`: the retry test fails;
- keep on every error: the drop test fails.

**Target.** The cold-boot series restarts from c1 on the rebuilt package. A c3-like run, with the home scope not yet
connected at the Return, must launch. Its timeline must show the error finish and the retry reply before the Activate.

**Status of this amendment: withdrawn after DC round 3 (dc-round3.md, REVISE).** The diagnosis of c3 above is
wrong.
- `ScopeProxy::Impl::Search` waits up to 2 s for the connection and then continues the same search. There was no
  "not connected" error: no "Search failed" line, and only one Unity Search, serial 940.
- In c3 the home scope's own sub-search of the Applications scope never returned within the 12.5 s capture, so
  Unity's Search("xterm") had no reply.
- The Return was dropped by the 5 s deadline, as designed, and (a)+(b) would not change that.
- The open question goes to C: is a first search that takes longer than the deadline in scope? The +unity22 control
  k1 took 7.96 s (logs/61-k1*).
- No code was written for the amendment.

## Revision 4: the deadline becomes 10 s (C, 2026-12-19)

**Measured.**
- First searches at the session start took 0.54, 2.55, 3.40 s (b1-b3), 1.53 and 2.33 s (c1, c2) and 7.96 s (k1, on
  +unity22).
- c3 hung for more than 12.5 s: the home scope's Applications sub-search never returned.
- With 5 s, k1 would still lose the Return.

**Change.** `MAX_PENDING_ACTIVATION_TIMEOUT` = 10000 ms, still counted from the Return and still rebuilt from the
stored Return time on a re-arm (C1). Nothing else changes.

**Why a late launch stays acceptable.** A pending Return is bound to the exact scope and text, and any key-down (except
Enter and modifiers), mouse press, double click, wheel, text change, scope switch or dash close cancels it. A launch
up to 10 s after the Return can therefore only happen while the user still sits in the open dash with the typed text,
the spinner turning, and has done nothing else. That is the user who is waiting for exactly this launch.

**Search that hangs beyond 10 s:** a recorded startup limit (c3, logs/56). Nothing is launched and nothing is shown.
That is today's behaviour in that case, too.

**Open for the DC** (C's questions):
- Is 10 s with the existing spinner acceptable against the stale-launch risk of Launchpad bug 1154364?
- Should anything else cancel the pending Return, for example focus moving to another window while the dash stays
  open?

**Target.** The deadline run delays the Applications scope's start by 13 s, past 10 s. Per C6, the dbus timeline must
show the home Search("xterm") reply more than 10 s after the Return, with results, and no launch.

## DC round 4: APPROVE with conditions (dc-round4.md)

- **C-a, done.** A pending Return is dropped when the machine resumes from suspend. `UScreen::resuming`, emitted on
  logind `PrepareForSleep(false)`, is connected to `CancelPendingActivation` (unity `caabc233`, with a test in
  `96823ed9`).
  - Without it, the monotonic deadline stops during suspend, and a reply right after resume could launch the app
    long after the Return.
  - Mutation m6, which drops the connection, fails `PendingReturnDroppedOnResume`.
- **C-b, recorded limit.** When another program owns the lock (light-locker, legacy mode), a lock from outside Unity
  does not hide the dash. That covers lid close, `loginctl lock-session` and light-locker's own lock. A pending Return
  can then launch behind the lock within the deadline. It does not get past the lock; the user finds the app after
  unlocking.
- **C-c, Verifier on target:**
  - a positive run with a first search of 5-10 s (Applications start delayed about 7 s, a replay of k1) launches
    exactly once;
  - the deadline run with a 13 s delay shows the C6 evidence.
- **C-d, done.** "5 s" is now "10 s" in the active sections above and in `debian/changelog` (`a5c6572d`). The round-2
  record stays as written.

