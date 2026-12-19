# UNITY-20261215-004 Design Challenger, round 4 (2026-12-19): deadline 10 s

Reviewed: DESIGN.md revision 4 at b6bfbe8, branch a12179bb.

**APPROVE**, with conditions. I read the design docs and the branch at `a12179bb` (`dash/DashView.cpp`, `dash/DashController.cpp`, `plugins/unityshell/src/unityshell.cpp`, `lockscreen/LockScreenController.cpp`, `UnityCore/GnomeSessionManager.cpp`, `unity-shared/UScreen.cpp`, `tests/test_dashview.cpp`) and edited nothing.

**Q1: 10 s with only the spinner.** Acceptable.
1. Launchpad bug 1154364 is about activating results left over from an earlier search. This path can't do that: it only launches when `OnScopeSearchFinished` reports the exact (scope, text) pair, and checks `search_string == search_bar_->search_string`. The longer deadline only means a later launch of the right result. The spinner turns for the whole wait, because `SetSearchFinished` runs only on the finish. That is the same feedback as at 5 s.
2. The evidence supports it. k1 took 7.96 s, so at 5 s a user who is plainly waiting would lose the Return.

**Q2: other cancels.**

3. Already covered through `HideDash` → `AboutToHide`:
   - HUD opening (`ShowHud` hides the dash; the Alt key is a modifier and doesn't cancel by itself).
   - Alt+Tab (`SwitcherController.cpp:361` sends a close request).
   - Spread and viewport switch (`initiate_spread`, `screen_viewport_switch_started`), and show-desktop.
   - A click outside the dash (`unityshell.cpp:1950-1975`), indicators, launcher-icon activation and the session dialog.
   - A screen lock through Unity's own lockscreen. This includes Super+L and lock-on-suspend when Unity owns the lock, because `PromptLockScreen` → `prompt_lock_requested` → `OnLockScreenRequested` hides the dash (`unityshell.cpp:4105`).
   - A monitor change doesn't hide the dash, but the binding is untouched, so no cancel is needed.
4. Focus moving to another window is not a real case. A window that is mapped or activated, an app that finishes starting, a dialog or another app raising a window all trigger `CompWindowNotifyFocusChange`. That calls `dash_controller_->ReFocusKeyInput()` (`unityshell.cpp:3613`), which pushes the dash back to the front and takes back input focus. The dash stays on top and keeps the keyboard, so the user is still in it. Notifications don't take focus. No extra cancel is needed.
5. A scope preview can't be opened by keyboard without an arrow key or Tab first, and those cancel. A right-click is a mouse press and cancels. With an empty model there is nothing to preview anyway.
6. Gap, minor, record it. When another program owns the lock (light-locker or legacy mode), `OnLogindLockRequested` returns early and the suspend handler skips the lock. So a lock from outside Unity (lid close, `loginctl lock-session`, light-locker itself) doesn't hide the dash. The pending Return can then launch behind the lock. That doesn't get past the lock, but the user finds the app after unlocking.

**Q3: deadline mechanics.**

7. Re-arm path: `SetPendingActivation` works out the remaining time in `gint64` from the stored Return time, so 10000 behaves the same as 5000. No problem.
8. Timer type: both `g_get_monotonic_time` and `glib::Timeout` use CLOCK_MONOTONIC, not CLOCK_BOOTTIME. Time spent in suspend doesn't count, so the 10 s means 10 s while the machine is awake. If the dash is open and the lock doesn't hide it (point 6, or lock-on-suspend off), a pending Return survives suspend. The scope's reply can then launch the app right after resume, minutes or hours after the Return in wall-clock time. That is the stale-launch case, and it is the only path where the wall-clock gap has no bound.
9. Tests: `test_dashview.cpp:331` sets `pending_activation_timeout_ = 200`, and no test asserts the default value, so the change doesn't affect them.

**Conditions**
- **C-a (point 8):** cancel the pending activation when the machine resumes. The simplest way is to connect `UScreen::GetDefault()->resuming` (already emitted from logind `PrepareForSleep(false)`) to `CancelPendingActivation`, with a unit test that emits it. If the author would rather not add this, C has to accept it explicitly as a recorded limit.
- **C-b (point 6):** record the outside-lock case in DESIGN and the README's known limits.
- **C-c (Verifier, on target):** add a positive run where the first search takes between 5 and 10 s (Applications start delayed about 7 s, a replay of k1). It must launch exactly once. Keep the 13 s deadline run, with the C6 evidence the design already requires: the home Search reply more than 10 s after the Return, with results, and the delay shown to be in effect.
- **C-d:** change "5 s" to "10 s" in the `debian/changelog` entry (line 7) and in the active parts of DESIGN: Invariant, the deadline item, Target "Deadline", Risks and the C1/C6 text. The round-2 record itself stays as written.
