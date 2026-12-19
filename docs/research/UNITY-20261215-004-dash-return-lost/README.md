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

## 5. Implementation and tests so far (state at the pause, 2026-12-18 21:50Z)

**Code** (unity repo, branch `b/UNITY-20261215-004`, on aca5c04 = +unity22):
- `2ce7542f` dash: the pending Return (DESIGN revision 2 with DC round 2 conditions);
- `001f5986` tests;
- `1175c1e9`, `a3df38ba`, `a12179bb` d/changelog +unity23. The entry states the stale-results limit and refers to
  Launchpad bug 1154364 without a closer.

**Unit tests** (`ut/`, a resolute chroot under /srv/build/B-1215-004/ut, harness of
docs/upstream/unity-stale-pending-action):
- `test-dashview`: 18/18 (3 old, 15 new), also on a rerun after the mutations (ut/results/01, 09).
- Each of the five mutations is caught (ut/results/summary.txt): m1 6 failures, m2 1, m3 1, m4 3, m5 1.
- Harness-only addition: Unity's icons copied to /usr/local/share/unity/icons in the chroot. Without them
  SearchBarSpinner segfaults in the old TestConstruct.

**Test build** (build-unity23):
- sbuild run 2 is the test build:
  - chroot tarball resolute-amd64-20261218T000000Z, sha256 604510aa5559e856f412cdbafa6e635b5c7bbf62f7b9fdc5c563092e16b925bd
    (fresh, per the refresh rule);
  - our nux +unity3 as build dependencies;
  - source 1175c1e9;
  - Status successful.
- Run 1 failed at configure because resolute's nux was used (build-unity23-run1-failed/).
- The changelog commits a3df38ba and a12179bb came after the test build. The gated build needs a rebuild in any case.

**Target, target2 from Clean-2 with the live stack plus the five runtime debs** (logs/41: sha256 match the manifest,
dpkg -V clean, apt-daily timers disabled for the test boots).

*Cold boots, session's first search, Return 0.2 s after typing, `READY=1` (Unity finished starting):*

| run | unity | Search("xterm") relative to Return: sent / reply | result |
|---|---|---|---|
| c1 (logs/50) | +unity23 | -0.594 / +0.931 | **launched**, Activate at +1.018 |
| c2 (logs/53) | +unity23 | -0.275 / +2.059 (Return inside the 300 ms window: re-arm path) | **launched**, Activate at +2.070 |
| c3 (logs/56) | +unity23 | +1.050 (home scope connected late) / no reply within 12.5 s: the home scope's Applications sub-search never returned | nothing launched: dropped by the 5 s deadline, as designed (dc-round3.md) |
| k1 (logs/61) | +unity22 | -0.274 / +7.689 | nothing launched (control) |

*Warm session, scopes restarted before each pending case and the Applications scope's start delayed 3 s by a
test-only D-Bus service file copy in ~/.local/share/dbus-1/services. warm.sh removes it at the end; it is not left on
the VM.* Runs 57 (+unity23) and 62 (+unity22, control), same order:

| case | +unity23 (57) | +unity22 (62) |
|---|---|---|
| W1 Return with results | launched at once | same |
| W13 arrows then Return | launched | same |
| W14 Return held 1.5 s | one xterm | same |
| W15 fast typing then Return | launched | same |
| W16 Alt+F2 | launched | same |
| W17 click on a result | launched | same |
| W12 "xtermzz" | xterm launched (the Applications scope's fuzzy match) | same |
| W18 scope browsing, W19 Super tap open/close, HUD opens | fine | same |
| W2 pending, then finish | **launched** at +0.21 s | nothing |
| W8 pending, then Shift | **launched** at +0.73 s | nothing |
| W3 Escape, W4 Down, W5 Tab, W6 Ctrl+Tab, W7 Super+A, W9 close/reopen, W10 click in the search bar, all while pending | nothing launched | nothing |
| W11 wheel | launched at +0.09 s: results were already there, so not a pending case (harness limit) | same |
| W20 repeat of W1 (sanity at the end) | launched | same |

*Lock smoke* (logs/52, 63):
- light-locker lock shows tty7 at 6 s and tty8 21 s after the lock, on +unity22 (control). That is light-locker's own
  delay before the greeter.
- Unity's lock with unity-lock-guard active.
- The lock-panel session menu opens: 1 popup.
- Unlock works.
- The same on +unity23.

*INVALID runs, kept with their reason:*
- logs/31: broken dash-visible detector. The hidden dash stays mapped, moved off screen.
- logs/32: stopping only the Applications scope left the home scope without results.
- logs/33, 34: a screenshot opened by an earlier stray Return had become a recent file.
- logs/51 W11-W19: a click on a recent-apps tile launched Firefox.
- logs/55 W9-W19: dash filter state changed by earlier keys. W1-W8 of 55 are valid.
- logs/30 (c1 of the first install): Super came before Unity had finished starting; that is case (a).
- On the VM, the zeitgeist history was moved aside once (logs/54, test-only). Clean-2 restores it.

**Known limits:**
- *Stale results.* When the dash still shows rows of an earlier search, such as the home page's recent apps, a fast
  Return activates one of them at once, as before. This is Launchpad bug 1154364, and the backlog task is
  UNITY-20261218-002. It is seen in 51 W11.
- *Slow first search.* The deadline is now 10 s (revision 4). A natural 6.27 s case launched (d2, the k1 case).
  A first search that takes longer than 10 s still launches nothing, as recorded for c3 (home scope sub-search hung for
  more than 12.5 s), d4 (reply at +10.53 s) and d8 (+12.54 s). That is a recorded startup limit.
- *Lock from outside Unity.* When light-locker owns the lock (or legacy mode), a lock that Unity does not handle
  does not hide the dash: lid close, `loginctl lock-session`, light-locker's own lock. A pending Return can then
  launch behind the lock within the deadline. It does not get past the lock (dc-round4.md, C-b).

## 6. Final test build and target series (2026-12-19, after the resume)

**Source.** unity `a5c6572d`:
- revision 4: 10 s deadline, a pending Return dropped on resume;
- the changelog with a new UTC date.

**Unit tests:** 19/19. Mutation m6 (no cancel on resume) fails exactly `PendingReturnDroppedOnResume`
(ut/results/10-12).

**Test build** (build-unity23-b):
- sbuild run 3, PID 729679, sbuild-unshare-Im1324 (removed by sbuild), Status successful;
- the same tarball 20261218T000000Z, nux +unity3 as extra packages;
- unity deb sha256 f518a2a460beab79…

**Target**, target2 from Clean-2, the live stack plus the five debs (logs/70-72; dpkg -V clean). Cold boots, `READY=1`,
Return 0.2 s after typing unless noted:

| run | condition | Unity's Search("xterm"): sent / reply, relative to Return | result |
|---|---|---|---|
| d1 (logs/80) | natural | -0.288 / +3.770 | launched, Activate +3.776 |
| d2 (logs/83) | natural | -0.289 / +6.261 | **launched, Activate +6.267**: 5-10 s, the k1 case (C-c) |
| d3 (logs/85) | Return 6 s after typing | -5.059 / +2.124 (the search took 7.18 s) | launched, Activate +2.149 |
| d4 (logs/87) | Applications start +7 s (test-only service file) | -0.313 / +10.531 | nothing: reply after the 10 s deadline |
| d8 (logs/95) | Applications start +13 s | -0.286 / **+12.538**, with results (shots/95-d8-late.png: XTerm, UXTerm, spinner stopped) | **nothing**, 0 Activate calls, 0 xterm 35 s after Return (C6). The override was in effect: activation took 14.5 s (logs/96) |

**Warm session on this build:**
- logs/81, W1-W9: all as expected.
  - Pending W2 (finish) and W8 (Shift) launched.
  - W3 Escape, W4 Down, W5 Tab, W6 Ctrl+Tab, W7 Super+A and W9 close/reopen cancelled.
  - Ordinary W1, W12-W18 the same as on +unity22.
- logs/84: W10 (a click in the search entry) and W11 (a wheel) cancelled. The W1 and W20 sanity cases launched.
  - The first W10 at (400,103) hit the "Filter results" expander. Its run is marked INVALID from W10 on.

**Lock smoke** (logs/82):
- light-locker lock: tty7 at 6 s, tty8 at 21 s;
- Unity's lock with unity-lock-guard active;
- lock-panel session menu: 1 popup;
- unlock works.

**INCOMPLETE runs, kept:**
- d5 (logs/89): the capture was too short to show the reply;
- d6 (logs/91): no proof that the reply carried results, and an apport dialog was on screen;
- d7 (logs/93): the reply came after the capture.

**Observations outside this task** (reported to C; no work on them here):
- indicator-session-service (published +unity2) aborted once, at the poweroff after d5:
  `users.c:583 my_get_user: assertion failed: (uid == accounts_user_get_uid (au))`. It happened during session
  teardown, after "X11 I/O error". The assertion is stock code; -003 did not touch it. It was seen 1 time in 3
  observed poweroffs. Crash file kept in /home/claude/work/b/B-1215-004-crash.
- Stock light-locker 1.8.0-3ubuntu4 SIGABRT on Clean-2 at login, before our packages were installed. This is the
  abort our light-locker +unity2 fixes.

**Verifier** (verifier.md): PASS, REVIEWED. Its unit-test rerun was 19/19 with exit status 0 (ut/results/13). It
confirmed the d4/d2 reading. Disclosed after its review:
- *C3 test double.* The unit tests stub `ScopeView::ActivateFirst` with a view that reports a flag. They do not use a
  proxy with `application://` rows and counted `Activate` calls. So the new bool return of `ActivateFirst` is
  exercised on target (d1, d2: both branches) and not in a unit test.
- *C1* (the deadline rebuilt from the stored Return time on a re-arm) has no unit test or mutation. It is checked
  by code review.
- *Scope switch, wheel, double click* have no unit test. They are covered on target: W6, W7, W11.
- *Cosmetic.* In DashView's constructor the new `resuming_connection_` line sits between the existing "If nux resets
  the focus…" comment and the code that comment describes. It is left as is, because moving it would change the
  tested source.

## 7. Publication and check on the live archive

- Published 2026-12-19T14:48:23Z in snapshot unity-resolute-20261215-004 (gate `gate/release-gate.json`, source
  `a5c6572d`, signer proposal 76facb24b56de426, approved by policy).
- Checked on target2 from Clean-2 against the live archive (`gate/target-verification.txt`, `gate/live-0*`):
  - the apt candidate and the installed version are +unity23, and the debs' sha256 equal the gated build;
  - the session's first search with Return at 0.2 s launched xterm when the 4.09 s search finished;
  - warm pending, cancel and ordinary cases behave as in section 6;
  - lock smoke is unchanged.
  - Clean-2 was restored and confirmed afterwards (live-04).
- The unity repository's default branch `unity/resolute` (github.com/Ubuntu-Unity-LifeSupport/unity) was
  fast-forwarded from `aca5c04d` to the published `a5c6572d`. There were no open PRs. `git ls-remote` shows
  `a5c6572d7ed39206154d0ae9640c60d1fa984bfc refs/heads/unity/resolute`.
