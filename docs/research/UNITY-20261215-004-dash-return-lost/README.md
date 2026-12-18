# UNITY-20261215-004: the dash loses a Return pressed during the session's first search

Found in UNITY-20261212-022 (its card, "The G3 launch failure is pre-existing"). Seen on +unity20 and +unity21,
mostly on slow boots. The dash launches nothing for the first name typed after login, with no message.

## 1. Reproduction (2026-12-18, target2 from Clean-2, unity +unity22 from the live archive)

Setup: `setup.sh` (logs/01). The apt-daily timers were disabled for the test boots. One run per cold boot with
`fix/dashtest.sh`: when compiz is AGE s old, press Super, wait 2 s, type `xterm`, wait Q s, press Return, and 10 s
later look for a new xterm process.

Passive observation:
- dbus-monitor on the scope interfaces (`com.canonical.Unity.Scope`, `ScopeChannel`), using dbus-monitor's own
  timestamps;
- the journal;
- screenshots (shots/).
`fix/dbustimeline.py` turns each dbus log into a timeline relative to Return (logs/1x-*-timeline.txt).

| boot | AGE | Q (Return after typing) | Unity's Search "xterm": sent / reply, relative to Return | result |
|---|---|---|---|---|
| b1 | 20 s | 0.2 s | -0.367 s / +0.177 s (0.544 s) | **nothing launched**; dash open with the result |
| b2 | 20 s | 0.2 s | -0.302 s / +2.251 s (2.553 s) | **nothing launched**; dash open with the result |
| b3 (control) | 20 s | 6 s | -6.088 s / -2.686 s (3.402 s) | xterm launched |
| b4 | 3 s | 3 s | Unity not started yet (see (a)) | **nothing launched**; Super and the name went to the desktop |

In every case the session's first search waits for the scope daemons to start through D-Bus. The home scope
activates the Applications scope only when the dash first searches, and the Applications channel opened up to about
2.5 s after that search started (b2). So the first search took between 0.54 s and 3.4 s on these boots.

## 2. Mechanism

### (b) Return during a slow first search

The code is `dash/DashView.cpp`, the same at unity/resolute 340dcc8 (+unity21) and at +unity22 aca5c04:

- `OnLiveSearchReached` runs `PerformSearch`, then starts a 300 ms timer (`MAX_ENTRY_ACTIVATE_WAIT_TIMEOUT`).
- `OnEntryActivated` (Return) checks whether that timer or the 40 ms live-search debounce is still running.
  - If neither is running, it calls `ActivateFirst()` at once.
  - Otherwise it sets `activate_on_finish_`.
- When the timer fires with `activate_on_finish_` set, it clears the flag and calls `ActivateFirst()`.
- `OnScopeSearchFinished` activates only if `activate_on_finish_` is still set.
- `ScopeView::ActivateFirst()` does nothing when the scope has no results.

So a Return that comes before the first results is lost on either path:
- Return within 300 ms of the search start: the timer fires, runs `ActivateFirst()` on empty results, and clears the
  flag. Then the search finishes with nothing pending.
- Return later than 300 ms but before the reply: `ActivateFirst()` runs at once on empty results, and no flag is set
  at all. This was the case in b1 and b2: Return came 0.37 s and 0.30 s after the search started.

When the results arrive later, the dash shows them and stays open (shots/b1-post.png, b2-post.png).

### (a) Super before Unity has started

- In b4, compiz was 3 s old, and the unityshell plugin had not finished loading.
- Its "DBus name lost 'com.canonical.Unity'" line, logged when Unity's D-Bus server is replaced and the shell is up,
  came 10.3 s after the Super press and 4.5 s after Return.
- Super, the typed name and Return all went to the desktop window: the active window was "Рабочий стол".
- At the check, 10 s after Return, the dash was open with an empty search (shots/b4-post.png). When it opened was
  not recorded.
- Before unityshell has registered its key bindings, there is nothing in Unity to receive the keys. X delivers them to
  the focused window, and they cannot be replayed afterwards. (a) is a session-startup limit, not a DashView defect.
- **Separate startup observation (no task opened):** in b4, Unity took about 10 s after the Super press to finish
  starting (compiz 3 s old at the press). Super and the keys typed in that window do not reach Unity.

## 3. Upstream

From a delegated read-only search: the git-ubuntu import, GitLab ubuntu-unity/unity, the lp:unity history, and the
Launchpad API.

**History of the rule.**
- `activate_on_finish_` dates from 2011 (LP #856205, Michal Hruby). Then a 500 ms safety timer cleared the pending
  activation, so a slow search launched nothing then too.
- The activate-on-timeout dates from 2013: 1000 ms, Nick Dedekind, probably LP #1159775.
- The current 300 ms rule, with the timer started at the live search, dates from 2015 (LP #1291950, Marco Trevisan,
  MP 257205). Its stated intent: activate on whatever results exist after 300 ms. An empty result set was not
  considered.

**No fix exists anywhere.**
- The code is unchanged in GitLab `ubuntu/devel`, in `master`, and in git-ubuntu resolute and the next series.
- The closest open bug is LP #1154364, "Search isn't completed before launching app" (Triaged). Its only merge
  proposal, MP 281357 from 2015, was never merged. It changes only the typing debounce, so it would not cover a slow
  first search.
- No Launchpad bug describes our sequence.

The HUD has no such rule: it sends the query string to the HUD service.

## 4. Right behaviour (for the DC)

**(b)** Keep a Return that came while the search for the current text is still running and the scope has no results,
then activate the first result when that search finishes. Bound it:
- drop the pending activation if the search does not finish within a deadline counted from the Return;
- drop it if the text changes, the dash closes, or the scope changes (the first one exists already:
  `OnSearchChanged`);
- with results already present, keep upstream's 300 ms behaviour unchanged.

The deadline is a design choice for the DC. Measured first searches took 0.54-3.4 s. Above about 2 s the launch
starts to feel unconnected to the key press, against the "stale Return" risk C named.

**(a)** Nothing in DashView to change. Recorded as a session-startup limit.
