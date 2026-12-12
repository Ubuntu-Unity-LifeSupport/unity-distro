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
status: PUBLISHED (cinnamon-session +unity10 under UNITY-20261201-007, unity +unity17 under UNITY-20261201-006, 2026-12-12); reproduced in the foreground (logs/02); existing fix NOT_FIXED (upstream-sweep.md); DESIGN round 1 REVISE (dc-round1.md), round 2 REVISE (dc-round2.md), round 3 APPROVE with conditions (dc-round3.md); both halves implemented, +unity17 unit tests done (unit-tests/); release rebuilds, the combined target2 test and the Verifier are open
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

## unity +unity17 (the Unity half; package branch b/UNITY-20261201-007, e23e3905)

On A's published +unity16 (62adc60a): the code 67800ecf, its tests 8395147b, the changelog 64b04a1d, and f4a51334, which
changes one line of one test (see below). It implements the Unity points of DESIGN.md.

### Unit tests (2026-12-10)

**They do not run in the package build.** Unity's build has unit tests off (UNITY-20261008-012), and with them on,
unrelated tests do not compile on GCC 15 (IndicatorEntry.h: uint32_t undeclared). A successful package build therefore
says nothing about these tests. They ran in separate test-only sbuilds, whose packages are never published.

Same 53 `TestGnomeSessionManager` tests, two trees. The full output, with every test name, is in `unit-tests/`:

| tree | passed | failed | output |
|---|---|---|---|
| +unity17 | 53 | 0 | unit-tests/u17.txt |
| 62adc60a (+unity16) with +unity17's test file | 48 | 5 | unit-tests/base.txt |

| new or rewritten test | on 62adc60a | on +unity17 |
|---|---|---|
| RepeatedExternalOpenDoesNotConfirm (the -007 defect) | FAILED: confirmed | OK |
| OwnInhibitedRequestConfirmsOnlyWithoutInhibitors | FAILED: confirmed | OK |
| CloseForgetsOwnPendingAction (-006) | FAILED: confirmed, no dialog | OK |
| CloseWithoutSessionManagerDialogKeepsOurs | FAILED: our dialog hidden | OK |
| StaleExternalPendingIsDroppedSilently | FAILED: Canceled sent | OK |
| CancelRequested (rewritten) | OK | OK |

- CancelRequested is a regression guard, not proof of the fix: the old code already behaved this way there.
- CloseForgetsOwnPendingAction first passed on 62adc60a as well. Its second request carried an inhibitor, and +unity16
  shows unseen inhibitors before it confirms, which hid the leftover pending action. f4a51334 reopens without an
  inhibitor, and the test now fails on 62adc60a.

How the run differs from the package (scripts in `unit-tests/`):
- `utest-rules.py`: debian/rules configures a second tree, obj-utest, with tests on, builds only
  test-gnome-session-manager there and runs it under dbus-run-session and xvfb-run. The package's own configure is
  unchanged.
- `utest-fixture.py`: a change to the test fixture, the same in both trees. GnomeManager can call CanShutdown on the test
  bus name before its own server owns it; SetUpTestCase then fails and gtest 1.17 skips every test. This is a race: it
  happened in our sbuilds of both trees on 2026-12-02, but not in the Verifier's native build. The fixture now owns the
  name first. This change is not in the package.
- The filter `TestGnomeSessionManager.*` leaves out the six parameterised InteractiveMode cases of the same file.
- `run-utest2.sh`: the 20261210T000000Z chroot, but packages from archive.ubuntu.com, because snapshot.ubuntu.com was
  failing.
- `prep-utest.sh` made the trees on 2026-12-02 from 64b04a1d and 62adc60a. The utest-rules.py and utest-fixture.py
  changes and the f4a51334 line were applied to both trees afterwards.
- The log's "logind GetSession call failed: ... does not match expected type" comes from the test's mock logind and
  appears in both trees.

### Verifier at f4a51334: INCOMPLETE (verifier-f4a51334.md)

No blocking defect in the code, but two unit tests that round-3 condition 5 requires are missing: Close with an
OWN_INHIBITED pending, and a stale OWN_INHIBITED dropped silently. It also found a small regression from +unity16: a
caller other than the session manager can replace an external request without the session manager being told Canceled.
Both are being addressed; the package head will change.

### The change after the first Verifier (33b62677, e2ad25ef, e23e3905)

Approved by the Design Challenger in its one-condition form (dc-round4.md); C agreed to the form below. Committed on
2026-12-12 after the test runs: 33b62677 (code), e2ad25ef (tests), e23e3905 (changelog).
- **Code:** a pending external or inhibited request is dropped silently only if the session manager is the caller. For
  any other caller Unity sends Canceled, as +unity16 does.
- **Tests, five:** CloseHidesOwnInhibitedDialog and StaleOwnInhibitedPendingIsDroppedSilently (round-3 condition 5),
  ExternalPendingReplacedByOtherCallerIsCanceled and its non-interactive variant (the fix), and
  CloseWithNothingPendingRequestsNoCancel (R3-6).

IsSessionManager is a synchronous bus call (500 ms timeout). It is made at most once per Open:

| pending | Open for | f4a51334 | proposed |
|---|---|---|---|
| nothing | any action | no call | no call |
| any request | the same action | one call | one call |
| own request | another action | no call | no call |
| external or inhibited | another action | no call | one call: the fix needs the caller |

If the call fails or times out, it returns false: the caller counts as not the session manager and Canceled is sent.

Test-only sbuilds (packages from archive.ubuntu.com, `unit-tests/run-utest3.sh`, filter widened to the six
InteractiveMode cases, 64 tests):

| tree | result |
|---|---|
| f4a51334 + the five tests | 62 passed, 2 failed (unit-tests/f4a51334-newtests.txt) |
| e23e3905 (the fix + the five tests) | **64 passed** (unit-tests/final-e23e3905.txt) |
| 62adc60a + all new tests | 56 passed, 8 failed (unit-tests/final-62adc60a.txt) |

The last two runs used the pinned 20261210T000000Z snapshot instead of archive.ubuntu.com (`unit-tests/run-utest5.sh`):
by the builder's clock at the time, the archive's InRelease was not valid yet (see "Builder clock" below).

On 62adc60a, the five failures of the earlier run fail again, and three of the new tests fail because they test
behaviour +unity16 does not have: CloseHidesOwnInhibitedDialog (Close keeps the pending request, and the next Open
confirms it), StaleOwnInhibitedPendingIsDroppedSilently (Canceled is sent) and CloseWithNothingPendingRequestsNoCancel
(every Close requests a cancel). The two replaced-by-another-caller tests pass there: +unity16 sends Canceled, which is
exactly what f4a51334 had lost.

**Verifier at e23e3905: PASS** (verifier-e23e3905.md).

The two failures on f4a51334 are the expected ones: ExternalPendingReplacedByOtherCallerIsCanceled (no Canceled) and
ExternalPendingReplacedByOtherCallerIsCanceledFirstWhenNotInteractive ("ConfirmedReboot Closed" instead of
"Canceled ConfirmedReboot Closed").

## Builder clock (2026-12-12)

The builder was resumed from a saved state and its clock stayed about 30.5 h behind; chrony rejected the new samples
and never stepped. C restarted chrony, which stepped the clock at 2026-12-12 01:20:09Z by +109672 s (chrony-step.txt).
- The cinnamon-session +unity10 build started before the step: its log shows "Build needed 30:33:59" and a start time of
  2026-12-10 18:49Z, which was really about 2026-12-12 01:17Z.
- Times written between the resume and the step that read 2026-12-10 18:4x-18:5x mean 2026-12-12 01:1x-01:20Z.
- The chroot stamp 20261210T000000Z is real.

## Release builds (chroot 20261210T000000Z)

- cinnamon-session 6.4.2-1+unity10 from fad7453 (build-csm10/): successful, lintian pass. The two debs are byte-identical
  to the 2026-12-02 build: cinnamon-session 9d6f8562…, cinnamon-session-common caada767….
- unity 7.7.1+26.04.20260306-0ubuntu3+unity17 from e23e3905 (build-unity17/): successful. Lintian "fail" with the same
  tags as the published +unity16 build (UNITY-20261129-003), apart from the version strings: the native version format,
  xorg as a dependency, and the uwidgets extension module. None comes from this change. The manifest lists our published
  libnux +unity3 as build dependencies.

## Combined target2 run (2026-12-12, the rebuilt debs)

Setup (logs/20-22):
- Clean-2 plus the live archive at 2026-12-12 02:26Z, which included unity-settings-daemon +unity18 (published
  01:50:31Z).
- Then `dpkg -i` of the rebuilt cinnamon-session +unity10 and unity +unity17. Hashes match build-csm10/ and
  build-unity17/; dpkg -V is clean; logout-prompt is true.
- After a cold cycle, compiz and the session manager run the new files. compiz's "(deleted)" mappings are xshmfence
  memfds, gvfs metadata and a SysV segment, not libraries.
- Keys were sent with the vbox tool. Each test was meant to run in its own cold boot with the session manager at least
  60 s old. The exceptions are listed here, and the Verifier's findings were rerun (logs/50-56, below):
  - The age line is recorded from logs/27 on, through boot-wait.sh. T1's session manager was about 69 s old (logs/22,
    23). For T2 (logs/24) and T4/T6 (logs/25-26) the age was waited for but not recorded.
  - t5n and its replacement ran in the T11 boot (logs/33). They are superseded by logs/53.
  - logs/39's valid control ran in the same boot as its invalid first attempt.
  - logs/38-39 are the T2 repeat and its control.

| test | log | result |
|---|---|---|
| T1, the -007 foreground reproduction: Logout(1), app inhibitor, a client 5 s late, no key | 23 | **pass**: alive 30 s after Logout(1), about 25 s after the late answer, Unity's dialog waiting; one Enter logs out |
| T2, switched away, Logout(1) with an app inhibitor, return after 40 s | 24, 38 | **first half pass**: the dialog is up on return and the session waits (+unity9/+unity15: logout with no click). **Second half fails**: the dialog takes no input after the return (below) |
| T3, the indicator's Log Out with an app inhibitor | 29 | **pass**: the first Enter shows a second dialog that lists the inhibitor; the second Enter logs out |
| T4 / -006 / (c): an own logout held by an XSMP client's interaction, then the client cancels | 25 | **pass**: dbus-monitor shows the session manager's Close and Unity's Closed; the dialog is hidden; IsSessionRunning true |
| T4 / T6: then an external Logout(0), no inhibitor | 26 | **pass**: the dialog stays 15 s with no key (no auto-confirm of the forgotten request); one Enter logs out |
| T7: foreground Logout(1) with an app inhibitor | 28 | **pass**: 20 s with no key; one Enter logs out, no loop |
| T8: Unity.Session.Logout, app inhibitor, a client 5 s late, no key | 30 | **pass**: alive 30 s, the dialog lists the inhibitor; one Enter logs out |
| T9: Logout(0) with only a client 20 s late | 31 | **pass**: the dialog keeps waiting after the answer; one Enter logs out |
| T10: the indicator's power-off, a client 3 s late | 34, 55 | **pass** (rerun, logs/55): the client answered 3 s after the query; one Enter on the focused Shut Down; the session manager logs "Requesting system shutdown" at the late answer, with no second Enter needed (the dialog may have shown for about 1.5 s after the query's 1 s timeout, DESIGN R3-1's expected path); the vbox tool saw the poweroff 8 s after the Enter; the previous boot's journal ends in poweroff.target. The first try used the wrong key (below) |
| T11: RequestReboot, app inhibitor, a client 8 s late; Restart | 32, 54 | **pass** (rerun, logs/54, screenshots 54-T11-1..4): Restart focused, Enter, the dialog closes; by +23 s, after the late answer, the dialog is back with the inhibitor; no reboot without a key; Escape, the session runs again. The order of the Opens between the query's 1 s timeout and the late answer was not captured. logs/32's "dialog back" screenshot is identical to the one before the keys and proves nothing |
| T12: external org.gnome.SessionManager.Shutdown, app inhibitor, a client 5 s late | 35 | **pass**: no poweroff in 30 s with no key; Shut Down + Enter: the vbox tool saw the poweroff 8 s after the Enter (wait_for_state 05:19:59-05:20:07 +02:00) |
| T5: foreground Logout(1), no inhibitor (a1) | 27 | **pass**: ends in 0.3 s |
| T5: non-interactive mode | 53 | **pass** (rerun in its own boot, r7.sh t5x): an external Logout(0) without inhibitors gets Open, then ConfirmedLogout and Closed at once (capture 53-rerun-T5-mon-t5x.txt); the session ends in 0.3 s with no dialog. The indicator's own logout shows the dialog anyway, see below (logs/33) |
| T5: UNITY-20261129-001 P1 and P7 | 36, 52 | **pass**: P1 ends in 31 s (+unity9 about 31 s); P7 (rerun, logs/52; the first run's log was lost to a relative path) holds the latch through IgnoreInhibitors, Cancel and Restart and ends 29 s later after the slow client, as on +unity9 |
| T4's control on unpatched Unity (DESIGN T4, "first on +unity15") | - | **not run on target**; the unit tests cover it (CloseForgetsOwnPendingAction fails on +unity16) |

Corrections to the design's test steps, found on target:
- **Keys in the dialogs.** SHUTDOWN mode (T10) opens with Shut Down focused, and Right wraps to Restart. In FULL mode
  (T12) Right focuses Lock, the first button. DESIGN R3-1's "Right, Enter" is wrong in both modes.
  - T10's first try sent Right, Enter: the guest restarted from inside, which our target rules forbid. The boot journal
    shows reboot.target. The guest came back healthy, and T10 was repeated after a cold cycle with Enter only.
  - T12 was checked by screenshot before Enter.
- **The indicator in non-interactive mode** still calls com.canonical.Unity.Session.RequestLogout (indicator-session
  `logout_now_unity`). Unity's RequestLogout always shows the dialog (SessionDBusManager.cpp:128-131); the setting is
  only read in the Open handler. This is unchanged by this task, so t5n tested the wrong path. The non-interactive
  property was tested with an external Logout(0) instead.

**Pre-existing defect found (T2, second half).** When Unity's end-session dialog is opened while the session's VT is
inactive, it takes no input after the return:
- Keys reach the X server on the session's VT, but keyboard focus stays on the desktop window. A mouse click on
  Log Out does nothing, and nothing goes out on the bus. compiz is alive (logs/38).
- The same happens when the dialog is opened by Unity's own com.canonical.Unity.Session.RequestLogout while switched
  away, without any session-manager request (logs/39). That path does not go through the code this task changes. The
  T2 dialog itself is opened from the changed Open handler (an external request with inhibitors).
- A fresh request from the indicator does not bring the keyboard back.
- Before this task the case was not reachable: the session logged out on return with no click, which is the -007
  defect.
- **Pre-existing, shown on +unity16 (logs/41).** The control downgraded only unity to the published +unity16, from our
  live archive, keeping cinnamon-session +unity10 and unity-settings-daemon +unity18. compiz mapped the +unity16
  libraries, none of them deleted. The dialog was opened with RequestLogout while switched away, and was just as dead
  after the return.
- Tracked as **UNITY-20261212-003** ("unity: end-session dialog opened while the session's VT is inactive takes no
  keyboard or mouse input after the user returns"). It is a known gap of this task, not a regression.

What the user can still do with the dead dialog (`ctl.sh`; logs/40 on +unity17, logs/41 on +unity16, the same in both):

| action | result |
|---|---|
| Enter, Escape | nothing; keyboard focus stays on the desktop window |
| a click on Log Out, on the close button, or outside the dialog | nothing |
| Super | the Dash opens behind the dialog |
| a click on a launcher icon | the application opens and gets the focus; the dialog stays drawn on top |
| Ctrl+Alt+L | the session locks; after unlocking, the dialog is still there and still dead |
| the indicator's Log Out, then Enter | the session does not end |
| an external Logout(0) | the session does not end; the session manager is back in RUNNING (IsSessionRunning true), not stuck in a request |

So the rest of the desktop stays usable, but the session cannot be ended from the UI until restart. Not tried: the
indicator's Shut Down or Restart, and a second switch away and back.

**How +unity17 changes its reach.** With +unity17, an external logout request with an app inhibitor that arrives while
the session's VT is inactive (the -007 path, T2) ends in this dead dialog. Before, it ended in an unrequested logout.
Without an inhibitor, a switched-away Logout(1) still ends in about 31 s (P1). UNITY-20261212-003 is pre-existing, but
this path now reaches it more often. The trade was accepted by C on 2026-12-12 and reported to May the same day: no
work is lost and the desktop stays usable.

**User-visible behaviour change (intended, DESIGN R3-2).** In non-interactive mode, an external request whose
inhibitors go away now waits for a click instead of going ahead.

Residual items of this task, on the board:
- UNITY-20261212-001: a unit test for Close after a user-cancelled external dialog.
- UNITY-20261212-002: the wording of the +unity17 changelog.
- UNITY-20261212-003: the end-session dialog opened while the VT is inactive takes no input.
- UNITY-20261212-006: an end-session request routed to the Gtk dialog (KEY_FORCE_GTK_END_SESSION) leaves Unity's own
  pending action set (the remaining -006 gap in DESIGN.md).
- UNITY-20261212-007: inhibitors_shown_ is a single flag, not a per-request set (the recorded limitation).

target2 was restored to Clean-2 afterwards and checked from inside (logs/42).

### Reruns after the Verifier (2026-12-12 04:04-04:37Z, logs/50-56)

target2 was set up again from Clean-2 with the same live archive and the same gated debs (hashes, dpkg -V clean,
logout-prompt true; logs/50). Every log went to an absolute path on the builder, and every guest-side output to ~/p1.
Each rerun had its own cold boot with the session manager 63-67 s old (logs/51-55).
- logs/51 checks the running versions: the session manager maps no deleted file; compiz only xshmfence memfds.
- logs/52 is P7, logs/53 the non-interactive check with its capture, logs/54 T11 with four screenshots, and logs/55
  T10 with the late client's output read in the next boot. logs/54's "Order seen" note was withdrawn: the order of
  the Opens was not captured.
- logs/56: target2 restored to Clean-2 and checked from inside.

unity +unity17 for its publication under UNITY-20261201-006 was rebuilt from e23e3905 with that task ID
(build-unity17-006/). All ten binaries and the .dsc are byte-identical to the tested build-unity17/
(build-unity17-006/compare-with-tested.txt).

## Earlier state, 2026-12-10 (paused; superseded)

- Both packages must be rebuilt: the gate refuses builds older than 7 days. build-csm10/ and build-unity17/ are the
  superseded 2026-12-02 builds (chroot 20261129T135236Z; unity from 64b04a1d), not published.
- The rebuild of cinnamon-session (chroot 20261210T000000Z) failed at install-deps: snapshot.ubuntu.com answered 502/503
  for 18 packages. The unity rebuild, from f4a51334, was stopped at install-deps. Neither compiled anything.
- Open, in order: unit tests on the two remaining trees; commit the change and the changelog sentence; Verifier on the
  final head; release rebuilds once C says the snapshot cache is ready (cinnamon-session fad7453, then unity); the
  combined target2 test; Verifier on the target evidence; two gates.
- target2: Clean-2 plus the live stack (cinnamon-session +unity9, unity +unity16), `~/.dirty` set, powered off.

## Publication (2026-12-12)

Both publications came from branch b/UNITY-20261201-007. Each had its own slot and was approved by C.

| | cinnamon-session 6.4.2-1+unity10 | unity 7.7.1+26.04.20260306-0ubuntu3+unity17 |
|---|---|---|
| task | UNITY-20261201-007 | UNITY-20261201-006 |
| source | fad7453 | e23e3905 |
| build | build-csm10/ | build-unity17-006/ (byte-identical to the tested build-unity17/) |
| db backup | ~/backups/UNITY-20261201-007-20261212T035529Z | ~/backups/UNITY-20261201-006-20261212T050817Z |
| snapshot | unity-resolute-20261201-007 (diff against 20261017-001: the four +unity10 records) | unity-resolute-20261201-006 (diff against 20261201-007: the eleven +unity17 records) |
| gate | gate-csm/release-gate.json, commit 6ee1661 | gate-unity/release-gate.json, commit 50789da |
| approval gaps | UNITY-20261212-003 | UNITY-20261212-003, -001, -002, -006, -007 |
| published | 2026-12-12T04:45:41Z | 2026-12-12T05:12:16Z |
| live check on target2 | gate-csm/target-verification.txt: PASS | gate-unity/target-verification.txt: PASS |
| default branch | cinnamon-session unity/resolute 2e3bd31 -> fad7453 | unity unity/resolute 62adc60a -> e23e3905 |

Live checks:
- Each ran from Clean-2 through apt full-upgrade from the live repository, with no helper or configuration of ours.
- Installed equals the candidate, dpkg -V is clean, and the downloaded debs equal the gated sha256.
- After a natural boot the new binaries run, and the menu's Log Out ends the session with one Enter.

target2 was restored to Clean-2 afterwards and checked from inside (logs/57).
