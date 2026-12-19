# UNITY-20261218-002: a Return made while the dash still shows an older search's rows launches one of them

Package: unity, base 7.7.1+26.04.20260306-0ubuntu3+unity23 (published 2026-12-19, unity/resolute a5c6572d).
Found in UNITY-20261215-004 (its README section 6, "Known limits", and logs/51 W11).

## 1. The behaviour

1. The user opens the dash and types a query.
2. The user presses Return before the search for that text has finished.
3. If the dash still shows rows of an earlier search, Unity launches the first of those rows, and not the first result
   of the typed text. The older rows can be the home page's recent applications, or the results of the text shown
   when the dash was last open.

+unity23 already keeps a Return made while there are *no* results and activates when the search for the current text
finishes. Its changelog leaves the stale-rows case as it was.

## 2. Mechanism, from the code (unity/resolute a5c6572d)

- `DashView::OnLiveSearchReached` (dash/DashView.cpp:1144) starts the search for the typed text, records
  `search_in_flight_`, and starts the 300 ms `activate_delay_` timer (`MAX_ENTRY_ACTIVATE_WAIT_TIMEOUT`, line 66).
- `DashView::OnEntryActivated` (line 1353) handles Return.
  - If the timer is running, or the live-search debounce has not fired yet, the Return becomes a pending activation for
    (scope, text).
  - Otherwise it calls `ActivateFirstOrWait` at once.
- When the 300 ms timer fires, a pending activation for the current text calls `ActivateFirstOrWait` (line 1415).
  That calls `ScopeView::ActivateFirst` (dash/ScopeView.cpp:1000), which activates row 0 of the first category of
  whatever is in the scope's results model. It never asks whether those rows belong to the current text.
- Only when the model is empty does +unity23 keep waiting, up to its 10 s deadline, for `OnScopeSearchFinished`.
- The results model keeps the previous search's rows until the new search's results replace them.

So the wrong row is launched when both of these hold:
- rows of an older search are on screen at the 300 ms mark (or at Return, when no search is in flight);
- the search for the typed text has not returned by then.

This is the deliberate 300 ms rule of LP #1291950: activate whatever exists after 300 ms. LP #1154364 is the open
report of its cost.

## 3. Reproduction (2026-12-19, target2 from Clean-2)

Stack: the live archive, with unity +unity23 (logs/01-setup.txt). Recent apps were seeded the way a user makes them:
pluma and mate-calc were launched from the dash in a warm session (logs/02-seed.txt; zeitgeist has 2 events each). The
apt-daily timers were disabled for the test boots.

Scripts: `fix/stale.sh` runs on target2 and `fix/coldrun.sh` on builder; `fix/dbustimeline.py` is taken from
UNITY-20261215-004.
- Super, then wait W s on the home page;
- type "xterm" at 80 ms per key, wait Q s, press Return;
- 10 s later, list the new processes of xterm, pluma, mate-calc and gnome-terminal;
- dbus-monitor records the scopes' Search and Activate calls; screenshots show the home page, the moment before Return,
  and the result.

| run | boot | W / Q | home page at typing | Search("xterm") for Unity | result |
|---|---|---|---|---|---|
| c1 (logs/10) | cold | 2 s / 0.2 s | empty (home search still running) | 0.42 s | xterm (right) |
| w1 (logs/11) | warm | 6 s / 0.2 s | the dash reopened with the last text "xterm" | ms | xterm (right) |
| c2 (logs/12) | cold | 6 s / 0.2 s | empty; the home scope's "" search had not returned 8 s after Super | 6.3 s; Activate at +6.23 s | xterm (right: +unity23 waited) |
| w2 (logs/13) | warm, after 20 min idle | - | **INVALID**: the session was locked by light-locker; the screenshots are black | - | - |
| w3 (logs/14) | warm | - | **INVALID**: the first Super after the unlock did not open the dash | - | - |
| w4 (logs/15) | warm | 2 s / 0.2 s, typed "pluma"; the dash reopened showing the last text's xterm rows | Unity's Activate at +0.086 s (the 300 ms mark) | pluma (right: the Applications scope had already flushed pluma rows) |

These natural runs did not give the wrong launch.

**What makes it rare here.** The three conditions are:
1. rows of an older search are on screen;
2. the search for the typed text has flushed no rows of its own by the 300 ms mark;
3. Return comes within that window.

- On a cold boot the home page has no rows yet, so (1) fails and +unity23's wait applies (c1, c2).
- In a warm session the Applications scope answers in milliseconds and flushes partial results, so (2) fails (w1, w4).
- (2) holds when a scope has to be started again for the new search. libunity's loader scopes (Applications,
  Commands) are written to exit after 45 s without a query plus 30 s (`PROCESS_TIMEOUT_SEC`, delegated source read).
  The loader did not exit here in 20 minutes of idle (the watch on target2, 19:47-20:06Z), so the natural trigger was
  not observed on this VM.
- **Why not.** The installed applications.scope (unity-lens-applications) has `Timeout=-1`, and libunity disables
  the idle exit for good for a negative value (logs/20; dc-round1.md). So in a default session the Applications
  scope starts again only after a crash or a kill. The stale-rows window then needs such a restart while the dash
  shows rows.

**Mechanism shown, with a test-only condition** (logs/16-18, `fix/setdelay.sh`, and `KILLLOADER=1` in stale.sh). With
the dash open on the last text's rows, the Applications scope loader was stopped by its exact PID, as after an idle
exit, and its D-Bus service file started it 3 s late.

| run | last text (rows on screen) | typed | Unity's calls | result |
|---|---|---|---|---|
| w5 (logs/16) | pluma | xterm | the override was not yet in effect (D-Bus had not re-read its service files); the scope came back in 0.36 s | xterm (right); not a test of the condition |
| w6 (logs/17) | xterm (XTerm, UXTerm) | pluma | Search("pluma") at -0.221 s; Activate at +0.093 s of `application://debian-xterm.desktop`; Applications search at +2.96 s | **xterm launched instead of pluma** (shots/17-w6-pre.png: "pluma" in the bar over the XTerm rows) |
| w7 (logs/18) | pluma | xterm | Search("xterm") at -0.222 s; Activate at +0.077 s | **pluma launched instead of xterm** |

The override was removed afterwards (logs/19: 0 files left; D-Bus config reloaded).

## 4. Upstream and existing fixes

From a delegated read-only search (sources: GitLab ubuntu-unity/unity, the git-ubuntu imports, the Launchpad API, AUR,
the libunity and unity-scope-home sources). **Outcome: NOT_FIXED.**

**History.**
- LP #749428 (2011, Fix Released in unity 3.8.4, with 6 duplicates, among them #750106 "Unity starts last selected
  application although something was typed in between") is this bug. Its fix then was that Enter waits for the
  search to finish; a second Enter launches what is shown.
- LP #1159775 (2013, Critical, "Hitting enter in dash has no effect until search finishes") moved the dash back towards
  activating at once.
- LP #1291950 (2015) set the current 300 ms rule.
- LP #1154364 is still open (Triaged/High).

**Current code.** The code is the same in GitLab ubuntu/devel (6f01ccb7) and master (2fb9954c), and in git-ubuntu
resolute, stonking and tenacious (b786511a, 7.7.1+26.04.20260306-0ubuntu3). The AUR unity 7.6.0 patch does not touch
the dash.

**Model behaviour.** `ScopeView::PerformSearch` (dash/ScopeView.cpp:838-873) never clears or marks the old rows. The
category models are replaced only on `model.changed` (a scope reconnect). On the daemon side, old rows survive until
the new results are flushed.

**Gaps.** The lp:unity bzr revisions of #1159775 and MP 257205 were not read. No dash design spec text was found beyond
LP #620945 and #729699 ("Enter activates the first displayed result").

## 5. Outcome (2026-12-19): DEFERRED

- The mechanism is proven: with a test-only scope restart, the wrong app is launched (w6, w7).
- The natural trigger is not reachable on a default 26.04 session. applications.scope has `Timeout=-1`, so the
  Applications scope does not idle-exit, and on a cold boot +unity23's wait applies.
- DC round 1 prefers recording this as a known limit. The conditions a fix would need (option B, with the
  same-text-reopen and error-path rules) are in dc-round1.md.
- No package change.
- Reopen if a wrong-app launch is reported in normal use, or if a scope crash or restart is seen while the dash shows
  rows.

