# UNITY-20261215-004 Design Challenger, round 3 (2026-12-18): the amendment for target run c3

Reviewed: DESIGN.md "Amendment (revision 3)" at cc45deb, logs/56-c3*, source of the test build.

REVISE

1. **The amendment's account of c3 does not match the source.** When the scope is not connected, `ScopeProxy::Impl::Search` (ScopeProxy.cpp:504–528) does not fail at once. It calls `WaitForProxyConnection` with `PROXY_CONNECT_TIMEOUT` = 2000 ms. If the scope connects within that time, the same search simply continues, with no error. Line 373 only writes a log line "Proxy scope not connected" and never produces an error. The only error on this path is `G_DBUS_ERROR_TIMED_OUT` ("Timed out waiting for scope proxy connection"), after 2 s.
   - In c3 the last keystroke was at −0.32 s and the debounced `PerformSearch("xterm")` came at about −0.27 s. The channel opened at +0.874 s, about 1.14 s later and inside the 2 s window.
   - So the search should have gone on through the wait-continuation path. `search_on_next_connect_` stayed false, and the ScopeView reconnect retry never ran.

2. **The c3 logs say the same.** `fix/dashtest.sh:42` keeps journal lines that contain `DashView`. Logs 55 and 57 show that this capture does record `DashView.cpp:1178 Search failed` warnings. An error finish for 'xterm', with 'xterm' in the search bar, would have logged one. `56-c3.txt` has none.
   - `56-c3-dbus.txt` has exactly one compiz Search: `:1.91` serial 940 at +1.050 s. That fits the continuation path, not an error followed by a retry.

3. **What c3 actually shows: the home scope never answered.** There is no method return to `:1.91` with `reply_serial=940` before the capture ends at about +12.5 s.
   - The home scope's own search of `masterscope/applications` (`:1.95` serial 58, +1.063 s) never returns. The files (59) and music (60) searches do return.
   - The Applications scope is activated at +1.07 s, but no Search is ever sent to it.
   - So the dash was waiting on a search that was really in flight. The 5 s deadline dropped the Return, as designed.
   - Changes (a) and (b) would not change c3's outcome. The proposed "c3-like run must launch" check would fail, or would pass only by chance on a run that takes a different path.
   - `56-c3-timeline.txt` lists calls but does not show that serial 940 never got a reply. The record should say so explicitly.

4. **Re-diagnose c3 before amending, then decide scope with C.** The open question is whether a home-scope sub-search that hangs for more than 10 s is in scope at all. Nothing in the dash can activate results that never arrive. It may belong as a recorded startup limit, next to (a), or as a separate scope-side task. Nothing on record shows that the "error, then retry" path has happened on target. If the author still wants to cover that path, it has to be shown first, with the 2 s timeout actually being hit.

5. **If the retry path is kept, the amendment as written has a hole.** `OnScopeSearchFinished` clears `search_in_flight_` on any finish, including an error (DashView.cpp:1172–1173). After an error finish that will be retried:
   - the 300 ms timer's `ActivateFirstOrWait` cannot re-arm (it needs `search_in_flight_ == CurrentSearch()`);
   - a Return that comes after the error but before the reconnect is not kept either.

   The design would have to keep `search_in_flight_` while `SearchWillBeRetried()`, or make the arming check also accept that state. Each case needs a test and a mutation.

6. **Checks against the source that hold, for any later revision:**
   - `search_on_next_connect_` is set in the callback before DashView's callback runs (ScopeView.cpp:860–867).
   - The flag is true exactly when a retry will follow on the next connect. It is set on a disconnect or an error while disconnected, and cleared on connect. Because `scope_connected_` is true only after a connect, a stale flag cannot coexist with an error while connected, such as the warm runs' InvalidChannel errors.
   - The retry runs only if the view `IsVisible()`. Dash close cancels through `AboutToHide`.
   - The retry's `Renew()` cancels the earlier in-flight search, and a cancelled search never calls back. A stored callback would turn that into a reported finish, which is correct.
   - The only other `PerformSearch` caller is DashView.cpp:1147, which always passes a callback, so nothing else could reuse a stale stored one.
   - DashView's binding check independently rejects a finish for an old text or scope.
   - Making `SearchWillBeRetried` virtual is fine: dash-lib is static and not installed.
   - The amendment cites the reconnect search at ScopeView.cpp:186; it is at :187.

7. **Lifetime is acceptable, with one condition.** A `std::function` built from `sigc::mem_fun` is not tracked by sigc. ScopeView's `connected.changed` lambda (ScopeView.cpp:179) is not in `conn_manager_`, unlike the other scope connections. Today that matters only to ScopeView itself. A stored callback widens it to DashView. If the retry path is kept: clear the stored callback in `~ScopeView`, and put the `connected.changed` connection in `conn_manager_`.

8. **Spinner side effect (C's point 3):** listing it is correct and it is acceptable. It only matters if the retry path stays.
