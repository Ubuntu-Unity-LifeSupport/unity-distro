# UNITY-20261212-003: Unity's end-session dialog opened while the session's VT is inactive takes no input

Owner: B, target-desktop-2. Package: unity (live 7.7.1+26.04.20260306-0ubuntu3+unity17). Found in UNITY-20261201-007 T2
(docs/research/UNITY-20261201-007-repeated-open-autoconfirm/logs/38-41).

## Symptom

The dialog appears when Unity's end-session dialog is requested while the user is on another VT, for example at the
greeter after a user switch. The request can be com.canonical.Unity.Session.RequestLogout or a session-manager request
that Unity shows. The dialog is drawn when the user comes back, but it takes no keyboard or mouse input.

- Enter, Escape and clicks do nothing: on Log Out, on the close button, and outside the dialog.
- Keys reach the X server, but X focus stays on the desktop window.
- The rest of the desktop works: the launcher, the Dash and Ctrl+Alt+L.
- Another request from the indicator, or an external Logout(0), does not end the session or bring input back. The
  session cannot be ended from the UI until a restart.
- unity +unity16 behaves the same (-007 logs/41), so the defect is older than the -007 change.

## Existing-fix discovery (2026-12-12, subagent, read-only)

Result: NOT_FIXED.

- gitlab.com/ubuntu-unity/unity/unity, all branches: the last change under shutdown/ is 6f0b2d2 (2023-02-22, SessionButton/
  SessionView). SessionController.cpp is unchanged since c3d5accb (2016). The newest commit is 6f01ccb (2026-04-21).
- Debian does not ship unity.
- Related open Launchpad bugs, neither with a fix:
  - [LP #1506095](https://bugs.launchpad.net/ubuntu/+source/unity/+bug/1506095) "Shutdown dialog is not working properly
    when the mouse is grabbed by something else" (Triaged/High).
  - [LP #1369971](https://bugs.launchpad.net/ubuntu/+source/unity/+bug/1369971) "unity style dialogs sometimes not
    clickable".
- No report mentions a VT switch or a user switch.

### Hypothesis from the code, to be measured

`session::Controller::Show()` (shutdown/SessionController.cpp:87-116) does three things once:
1. enables the input window;
2. calls `GrabPointer()` and `GrabKeyboard()` and ignores their results;
3. calls `SetInputFocus()`.

Nothing retries these. When a view is already visible in the same mode, `Show()` returns early (:93-95), so another
request does not redo the grab or the focus.

nux's `GraphicsDisplay::GrabPointer/GrabKeyboard` makes the real XGrabPointer/XGrabKeyboard and returns false on a
refusal without logging it. nux handles a click outside the dialog only while its pointer grab stack is non-empty
(Nux/WindowCompositor.cpp:619-629). That a click outside the dialog does nothing therefore points to a pointer grab nux
never got. The lock screen (lockscreen/LockScreenBaseShield.cpp:115-137) checks its grabs and retries them on
`screen_ungrabbed`.

Other candidates:
- `PluginAdapter::IsScreenGrabbed()` probes with XGrabKeyboard on root and ungrabs, on the same connection.
- `SaveInputFocus`/`RestoreInputFocus` keep a single slot shared with the lock screen.

## Reproduction and measurement

The scripts in this directory:
- m3.sh runs on target2 as mike, one step per cold boot.
- grabs.bt holds passive uprobes on compiz's XGrabKeyboard/XGrabPointer return values, XUngrab*, XSetInputFocus, and
  nux's GraphicsDisplay::Grab* return values.
- grabtest.py is an ordinary X client. It takes the keyboard/pointer grab on root and releases it at once. The X status it
  gets back says whether another client holds the grab.

The cases:
- fg: the dialog requested with the VT active.
- away: the dialog requested at the greeter; return after 40 s.
- lockfg: the dialog requested in the foreground, then a lock and an unlock.

### Results (2026-12-12 10:01-10:15Z, target2: Clean-2, live repository, unity +unity17)

- logs/01-setup.txt: setup. The live archive's InRelease is dated 07:28:39Z. Versions: unity +unity17, compiz +unity3,
  libnux +unity3, light-locker +unity6, cinnamon-session +unity11. `dpkg -V unity` is clean.
- logs/02-fg.txt: foreground, first run. bpftrace attached after the open, so this run has no trace of the open.
- logs/03-fg-rerun.txt and 03-bt-fg.txt: foreground, rerun in the same boot with the tracer attached first.
  - Controller::Show gets XGrabPointer 0 and XGrabKeyboard 0 (GrabSuccess).
  - grabtest from another client gets AlreadyGrabbed for both, so Unity holds the grabs.
  - Escape closes the dialog: Controller::Hide, then XUngrab*, then RestoreInputFocus.
  - In this working case `xdotool getwindowfocus` also names the desktop window, so X focus does not tell the two
    cases apart. The grab does.
- logs/04-away.txt, 04-bt-away.txt and 04-away-dialog-dead.png: away, cold boot.
  - Switching away locks the session (LockedHint yes).
  - RequestLogout times out at the greeter.
  - Unity runs Controller::Show at 10:10:22.06Z, right after `loginctl activate` and before `unlock-session` (10:10:23Z).
    There XGrabPointer returns 1 and XGrabKeyboard returns 1 (AlreadyGrabbed), and nux GraphicsDisplay::Grab* returns
    false.
  - Nothing tries the grab again.
  - From 10:10:29Z no client holds a grab (grabtest 0/0), yet the dialog stays mapped and Escape does nothing.
- logs/05-away2.txt and 05-bt-away2.txt: away, second cold boot, with every X client traced.
  - light-locker (pid 2810) takes XIGrabDevice at the lock (10:13:54Z).
  - Unity's Show at 10:14:33.94Z gets AlreadyGrabbed for both grabs.
  - light-locker releases its grabs at the unlock (10:14:35.62Z, XIUngrabDevice x2).
  - Unity never asks again, so the dialog stays dead.

Root cause, measured: Unity's request reaches Controller::Show when the session is active again but still locked.
light-locker then holds the X keyboard and pointer grabs. Controller::Show asks for the grabs once and ignores the
refusal, and nothing tries again after light-locker releases them. This is the same class as LP #1506095, where another
client holds the grab. The component is unity, shutdown/SessionController.cpp. compiz and nux behave as asked.

Next (fix direction, before the Design Challenger): check the grab results in Show, retry while the view is shown and a
grab is missing, and retry also on a repeated request for the visible view.

### Correction after the greeter runs (logs/15, logs/16)

On a real greeter return (unlock at the greeter, logs/15), light-locker releases its grabs before the VT switches back,
so Unity's first try already succeeds. The dead dialog needs the session's VT to become active while the session is
still locked. A user reaches that with Ctrl+Alt+F<session VT> at the greeter (logs/16): the VT shows light-locker's
"Сессия заблокирована" screen for a few seconds and then goes back to the greeter. Unity handles the pending request in
that window, and its grabs are refused (logs/16, +unity18: XGrab* 1 at 12:48:35.85Z). `loginctl activate` in m3.sh
`away` produces the same window.

## Fix: unity 7.7.1+26.04.20260306-0ubuntu3+unity18

Design: DESIGN.md, revision 2. Design Challenger: REVISE (dc-round1.md), then APPROVE (dc-round2.md).

Package branch b/UNITY-20261212-003:
- 3ee8acf7 "SessionController: retry the grabs the end-session dialog did not get".
- cc3e71e9 changelog +unity18.

Build: build-unity18/, chroot 20261210T000000Z, nux +unity3 build-deps from the live archive (build-deps/), sbuild
EXIT=0.

### Target results, +unity18 (target2: Clean-2, live stack, dpkg -i of the built debs, logs/08)

| Run | Log | Result |
|-----|-----|--------|
| away (activate, then unlock-session) | logs/10 | First try refused (1/1). 0 attempts while locked. Light-locker ungrabs at 12:34:56.2359Z; 7 ms later a logind property change kicks the retry (stack: DBusProxy OnPropertyChanged, then GrabInput; by timing LockedHint, since Active became yes 1.5 s earlier) and both grabs succeed (0/0). X focus moves to the dialog. Escape closes it; grabtest 0/0 afterwards. |
| hold (grabtest holds both grabs for 30 s, dialog in the foreground) | logs/11 | First try refused. The retries come at intervals of 0.33, 0.21, 0.41, 0.84 and 1.62 s, then every 2.0 s at the cap: 17 refused retries between 12:38:13.44Z and 12:38:40.76Z. The first 100 ms interval came late; why was not measured. After the release, compiz screen_ungrabbed (UnityScreen::handleEvent) kicks the regrab at 12:38:40.97Z; the release itself is not traced (python-xlib does not use libX11), so it lies between the refused tick at 40.76 and 40.97. Escape closes the dialog. |
| fg | logs/12 | One XGrabPointer/XGrabKeyboard pair, 0/0, no retry: the same X calls as +unity17 (logs/03). Escape closes. The GrabPointerRemove/GrabKeyboardRemove pairs after Show also appear on +unity17 fg (logs/03). |
| lockfg (dialog in the foreground, then lock-session and unlock-session) | logs/13 | Unity holds the grabs from the first try and makes no further grab call while it holds them; the patch adds nothing in this path (+unity17 holds the same grabs, logs/03). Escape still closes the dialog. |
| awayenter (away, then Enter) | logs/14 | After the regrab (12:43:38.18Z), Enter activates Log Out and the session ends (session 3 gone). |
| awaygreeter (real greeter login) | logs/15 | light-locker ungrabs before Show; the first try succeeds. Escape closes the dialog. |
| awaykeys (Ctrl+Alt+F8 at the greeter, then a greeter login) | logs/16 | First try refused while the locked VT is shown (screenshots and keystroke times: logs/16-side-observations.txt). 0 attempts while locked, back at the greeter. After the login, light-locker ungrabs at 12:48:54.7288Z and the retry gets 0/0 at 12:48:55.2198Z. The dialog has focus and Escape closes it. |

The test password of target2 was set to a known value (`chpasswd`) for logs/15-16; target2 is restored to Clean-2
afterwards.

## Verification

Verifier (independent subagent, REVIEWED, 2026-12-12): PASS (verifier-cc3e71e9.md).

Session unit tests (unit-tests/u18.txt, test-only build of cc3e71e9): test-session-controller 20 passed, test-session-view
20 passed, test-gnome-session-manager 64 passed; 0 failed, 0 skipped; every binary exit 0. They run non-embedded, so the
retry code itself is covered by the target runs, not by them.

## Publication (2026-12-12)

| | unity 7.7.1+26.04.20260306-0ubuntu3+unity18 |
|---|---|
| task | UNITY-20261212-003 |
| source | cc3e71e9 (b/UNITY-20261212-003) |
| build | build-unity18/ (the tested build) |
| db backup | ~/backups/UNITY-20261212-003-20261212T125525Z (list sha256 4c66d49cac85f07a1e8bc21d08b4711740e8e5feded7ceb1370dec1118c92e57) |
| snapshot | unity-resolute-20261212-003 (diff against the live 20261212-014: the eleven +unity18 records, gate/snapshot-diff.txt) |
| pool check | gate/pool-check.txt: PASS |
| version safety | gate/version-safety.json: SAFE |
| peer notice | gate/peer-ack.txt: ACK |
| known gaps | UNITY-20261212-006, -007 (not touched), the related UNITY-20261212-015 |
| published | 2026-12-12T14:52:46Z by publish_aptly.py --gate; the signer stopped at the console and May approved proposal f3df8dd22570b5e1; publish record ~/coordinator/publish-records/UNITY-20261212-003.json (post-publish check PASS) |
| live check | gate/target-verification.txt: target2 from Clean-2, full-upgrade from the live repository, installed = candidate, downloaded debs = the gated sha256, dpkg -V clean; away run on the live package (logs/21): regrab after the unlock, Escape closes the dialog |
| unity/resolute | fast-forwarded e23e3905 -> cc3e71e9 (ls-remote 2026-12-12T15:19:49Z) |
