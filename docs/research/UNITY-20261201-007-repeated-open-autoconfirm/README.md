# A repeated end-session Open auto-confirms in Unity (UNITY-20261201-007, with UNITY-20261201-006)

Owner: agent B (target2). Assigned by C on 2026-12-01, ahead of part 2 of UNITY-20261017-003, because a return to a
switched-away session with an app inhibitor logs the user out with no click (UNITY-20261129-001 logs/15 on +unity9,
logs/23 on +unity8).

```yaml
task: UNITY-20261201-007 (with UNITY-20261201-006)
title: cinnamon-session/unity - a late client answer re-opens Unity's end-session dialog, and Unity takes a repeated Open
  of the pending action as the user's confirmation (app inhibitors bypassed, also in the foreground); Unity's
  pending_action_ survives a cancel of a Unity-initiated request
packages: cinnamon-session 6.4.2-1+unity9 (live), unity 7.7.1+26.04.20260306-0ubuntu3+unity15 (live)
target_series: resolute
status: reproduced in the foreground (logs/02); existing fix NOT_FIXED (upstream-sweep.md); DESIGN round 1 REVISE (dc-round1.md), round 2 REVISE (dc-round2.md), round 3 APPROVE with conditions (dc-round3.md); Unity part waits for K2 (+unity16), cinnamon-session part (+unity10) pending C
```

## Code reading

All line numbers are for live sources: cinnamon-session +unity9 (2e3bd31, patched tree) and unity +unity15
(`ca2287d6`, `UnityCore/GnomeSessionManager.cpp`).

### cinnamon-session opens the dialog again for the same request

- After the end-session query, `end_session_or_report_inhibitors` asks the shell whenever
  `shell_dialog_wanted || ! end_session_dialog_is_shown (manager)`.
- `end_session_dialog_is_shown` (:4088-4100) is TRUE only for a running Gtk dialog process or an `org.Cinnamon` owner.
  It does not look at `shell_dialog_open`, which `open_shell_dialog` sets for Unity's dialog.
- In a Unity session it is therefore FALSE after the first Open too.
- Every later re-entry calls `open_shell_dialog` again. A re-entry is any client answer or exit while QUERY_END_SESSION
  is held, and because `query_clients` is empty by then, each one calls `query_end_session_complete` again.
- This was noted by the Design Challenger in UNITY-20261017-003 round 2 #8 and UNITY-20261129-001 round 5 #8.

### Unity confirms a repeated Open of the pending action

`GnomeManager::Impl::OnShellMethodCall("Open")`, at :359-447:
1. A first Open from the session manager for an external request with inhibitors sets `pending_action_ = action`,
   shows the dialog through `RequestDialog(action, true)`, and sets `inhibitors_shown_ = true`.
2. A second Open of the same action from the session manager then matches `pending_action_ == action`. Because
   `inhibitors_shown_` is already TRUE, it goes to the confirm branch: `ConfirmLogout/Reboot/Shutdown` and `Closed`.
3. cinnamon-session receives `Confirmed*` and runs `do_inhibit_dialog_action`, which sets FORCE: the session ends past
   the app inhibitors, and the user never clicked.

`pending_action_` has two meanings:
- "Unity asked the session manager for this action, and its Open is the callback that confirms it". This is set by
  `GnomeManager::Logout/Reboot/Shutdown`, :828-904.
- "a dialog for an external request is up and waiting for the user". This is set in the Open handler.

The repeated Open is taken in the first meaning.

### UNITY-20261201-006

- `GnomeManager::Logout/Reboot/Shutdown` set `pending_action_` before they call the session manager.
- If that request is cancelled without an Open, `pending_action_` stays set, for example when the +unity9
  inactive-session path or a NotInRunning reply ends it.
- The stale-drop rule in the Open handler (:378-390) drops it only for another action or another sender. A later
  NORMAL request for the same action, from the session manager, is therefore confirmed at once.

## Next

1. Reproduce in the foreground: an app inhibitor plus a client whose answer comes 5 s late, then Logout(1); expected,
   per the code, a logout with no click (`r7.sh fg7`). Then the same on the published +unity8 for comparison.
2. Existing-fix check: upstream unity (gitlab ubuntu-unity), gnome-session/gnome-shell's handling of a repeated Open.
3. A design for the DC, covering:
   - cinnamon-session: a single Open per request (`shell_dialog_open` counts as shown);
   - Unity: a repeated Open of an external request refreshes the dialog and never confirms, and a cancel clears
     `pending_action_`;
   - the overlap with part 2's 2B (UNITY-20261017-003).

## cinnamon-session 6.4.2-1+unity10 (the cinnamon-session half; package branch b/UNITY-20261201-007, fad7453)

One patch on the published +unity9 (2e3bd31), `Tell-the-shell-when-a-request-ends-and-let-a-confirmed-re.patch`, plus
the changelog. It implements DESIGN.md points 5 and 6 with the round-3 conditions:
- `cancel_end_session_full (manager, from_shell)`: only the shell's own Canceled passes TRUE. A cancel from anywhere
  else sends the shell's Close, asynchronously and only if the name has an owner. Both kinds clear
  `shell_dialog_wanted` and `shell_dialog_open`, after the early returns.
- In `end_session_or_report_inhibitors`, a NORMAL request with the shell's dialog open, which nothing inhibits any
  more, asks the shell again instead of `end_phase`.

C decided on 2026-12-02 that this ships first, as +unity10. Part 2 of UNITY-20261017-003 becomes +unity11. The Unity
half follows as unity +unity17, on A's +unity16 (62adc60, published 2026-12-02 16:46:55Z).

**Build** (`build-csm10/`): chroot 20261129T135236Z, successful, lintian pass; in the changed files only the three warnings the +unity9 build had; orig
from pristine-tar. Debs: cinnamon-session 9d6f8562…, -common caada767….

**target2**, the published stack with unity **+unity15**, as C asked (logs/10).
1. Clean-2, then the live archive. The first full-upgrade failed with rc=100; the log does not say why.
2. `dpkg -i` of +unity10 then went onto the stock packages. +unity9 was never installed.
3. The retry full-upgrade brought in unity +unity15, u-s-d +unity17, light-locker +unity6 and compiz +unity3.
4. `dpkg -V` was clean after the retry, and logout-prompt was true.

So the stack tested was cinnamon-session +unity10 on the published packages. Each test ran in its own cold boot.

| C's condition | test | log | result |
|---|---|---|---|
| (a) no regression | foreground Logout(1), no inhibitor | 12 | ends in 0.3 s |
| (a) | foreground Logout(1) with an app inhibitor | 13 | Unity's dialog stays (20 s, no key); Enter logs out |
| (a) | external Logout(0), no inhibitor | 14 | the dialog stays (15 s, IsSessionRunning true); Enter logs out |
| (a) | Unity's own menu: the indicator's Log Out with an app inhibitor | 15 | first Enter → Unity shows the inhibitor (:418) → second Enter logs out; as before |
| (a) | Unity's own menu: the indicator's Shut Down | 16 | the SHUTDOWN dialog, one Enter, the guest powers off in about 6 s |
| (b) the foreground -007 reproduction | app inhibitor and a late client, Logout(1), no key | 11 | **unchanged: logout with no click** about 0.1 s after the late answer. Logout(1) is NO_CONFIRMATION, so point 6 does not apply; the re-Open carries the app inhibitor and Unity +unity15 confirms it. Fixed only by the Unity half |
| (c) cancel → Close | an own logout (indicator, Enter) held by an XSMP client's interaction; the client then sends InteractDone(cancel=True) | 17 | the session is back in RUNNING (ShutdownCancelled, IsSessionRunning true), and a fresh logout from the indicator then worked with one Enter. **Not shown**: that cinnamon-session sent Close. No D-Bus capture was taken, and the screenshot after the cancel cannot tell, because Enter had already hidden Unity's dialog (Verifier, verifier-fad7453.md). To be repeated with dbus-monitor in the combined test with the Unity half |

Not covered here:
- A Reboot from Unity's menu: rebooting from inside the guest is not allowed. The shutdown path covers the same code.
- -006 itself: on +unity15, Unity's Close does not clear `pending_action_`. That part needs the Unity half.

target2 was restored to Clean-2 afterwards and checked from inside (logs/18).

Known gap for +unity10: **the Unity half**. UNITY-20261201-007 stays open until unity +unity17.

## Stopping point (paused 2026-12-02)

- unity +unity17 is built from packages/unity 64b04a1d (build-unity17/, Status: successful). The manifest lists our published libnux +unity3 (from /srv/aptly/public/pool) as extra build dependencies.
- The unit-test proof is still running: test-only sbuilds of +unity17 and of 62adc60 + the tests commit, in /srv/build/B-1201-007-utest.
  - unity's package build has unit tests off (UNITY-20261008-012). With them on, unrelated tests fail to compile on GCC 15 (IndicatorEntry.h: uint32_t undeclared).
  - So the run configures a separate obj-utest tree with tests on, builds only test-gnome-session-manager and runs it under dbus-run-session + xvfb-run. The shipped configure is unchanged.
  - Results not yet recorded.
- Not started: the combined target2 test of cinnamon-session +unity10 + unity +unity17, the Verifier, the gates.
- target2: Clean-2 (no ~/.dirty), idle, running.
