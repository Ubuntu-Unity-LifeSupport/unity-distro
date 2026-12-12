# UNITY-20261212-003 fix design (unity +unity18)

## Facts (measured, card section "Results")

1. `session::Controller::Show()` (shutdown/SessionController.cpp:87-116, live +unity17) calls
   `view_window_->GrabPointer()` and `GrabKeyboard()` once, as `void` InputArea wrappers, and drops
   `WindowCompositor::GrabPointerAdd/GrabKeyboardAdd`'s bool.
2. Opened in the foreground, XGrabPointer and XGrabKeyboard both return 0, and Escape closes the dialog (logs/03).
3. Opened while away, compiz handles the RequestLogout as the VT returns (`loginctl activate`), while the session is still
   locked. light-locker has held XI grabs since the lock (XIGrabDevice at the lock, XIUngrabDevice at the unlock), so
   XGrabPointer and XGrabKeyboard both return 1 (AlreadyGrabbed). nux returns false and puts nothing on its grab stacks.
   Nothing retries, so after the unlock no client holds a grab, the dialog is mapped, and no input reaches it (logs/04,
   logs/05).
4. While a view is visible in the same mode, `Show()` returns early (:93-95), so a repeated request does nothing for the
   grabs either.
5. `WindowCompositor::GrabPointerAdd/GrabKeyboardAdd` are idempotent for the area that already owns the grab: they
   return true without a new X grab (nux WindowCompositor.cpp:2338-2342 and the keyboard twin). `Hide()` already calls
   `UnGrabPointer/UnGrabKeyboard`, which do nothing for an area not on the stack.
6. The lock screen does the same job: `BaseShield::GrabScreen` (lockscreen/LockScreenBaseShield.cpp:115-137) checks
   `GrabPointerAdd && GrabKeyboardAdd` and retries on failure. It retries on `WindowManager::screen_ungrabbed`, which is
   a compiz grab release. light-locker is another X client, and its release emits no compiz signal, so that trigger
   does not fire here.

## Change: one patch, shutdown/SessionController.{h,cpp}

- New private member `glib::Source::UniquePtr regrab_timeout_;` and two new methods:
  - `bool TryGrabInput()` asks for both grabs through the compositor:
    `wc.GrabPointerAdd(view_window_.GetPointer())` and `wc.GrabKeyboardAdd(...)`. Both run even when the first one
    fails, so a pointer grab is held as soon as it can be. It returns true only when both are held.
  - `void GrabInput()` calls TryGrabInput(). On failure it starts a `glib::Timeout(GRAB_RETRY_INTERVAL = 100 ms)`, unless
    one is already running (`IsRunning()`). Each tick calls TryGrabInput(). On success the tick calls
    `view_window_->SetInputFocus()` and `nux::GetWindowCompositor().SetKeyFocusArea(view_->key_focus_area())` again, the
    same two calls Show() makes, and returns false to end the timer. The tick never resets `regrab_timeout_` from
    inside its own callback.
- `Show()`:
  - Under `IsEmbeddedWindow()`, `GrabInput()` replaces the two void grab calls. EnableInputWindow stays as it is. The
    first attempt still happens at the same point, so the foreground case is unchanged: both grabs succeed, no timer
    starts, and the X calls are the same.
  - The early return for a visible view in the same mode (:93-95) first calls `GrabInput()` when embedded. If the grabs
    are already held, that adds nothing (fact 5). If they are missing, a repeated request takes them again or starts
    the retry. This is the case "a fresh request from the indicator does not bring input back".
- `Hide()` and `CloseWindow()` stop the retry with `regrab_timeout_.reset()` before ungrabbing. `CloseWindow()` also sets
  `view_window_` to null, and a tick must never run after that.
- There is no limit on retries while the dialog is shown. The cost is two synchronous X round trips every 100 ms, only
  while a visible dialog lacks a grab, for example while the unlock dialog is in front. The timer ends with the dialog.
  A limited retry followed by a hide would close a dialog the user never saw. That is the `cancel_on_failure` choice the
  lock screen makes, and it is wrong here.
- Not changed:
  - nux: its grab failure goes unlogged; that is cosmetic.
  - compiz.
  - `PluginAdapter::IsScreenGrabbed`, the same-client probe. It can drop a held X grab while nux still thinks it owns
    the grab. That was not observed here, and fixing it would be a separate change.
  - The lock screen.
  - When RequestLogout is handled. Deferring the dialog until the unlock would need logind state in the controller;
    the retry covers that case without it.

## What the user sees

- Away case: the dialog is drawn after the return, as before. As soon as light-locker releases its grabs at the
  unlock, the next tick within 100 ms takes them, and Escape, clicks and Enter work.
- A dialog opened while any other client holds a grab, such as an open menu (LP #1506095), becomes usable once that
  grab is released. Before, it stayed dead.
- Foreground: unchanged.

## Tests

- Target, the decisive one: m3.sh `away` on the patched build. Expected:
  - Show's first XGrab* returns 1;
  - the timer ticks while the session is locked;
  - after the unlock a tick gets 0/0, and grabtest then reports AlreadyGrabbed, which means Unity holds the grabs;
  - Escape closes the dialog (no SessionManager window left);
  - a second away run checks the click path, the Log Out button, and that the session ends.
- Target: `fg` unchanged, with one XGrab pair, no retry, Escape works. `lockfg`: the dialog is open in the foreground,
  then lock and unlock, and the dialog must still work. This tests the case where Unity holds the grab first.
- Unit tests: the existing obj-utest harness for test_session_controller (15 tests) must pass. The test environment is
  not embedded (IsEmbeddedWindow false), so the new code does not run there. A unit test of the retry would need a
  fake compositor grab, which nux does not offer; the target test is the regression test.

## Revision 2 (after DC round 1: REVISE, dc-round1.md)

This revision replaces the "Change" section above where the two differ.

- **Retry mechanism.** It is a hybrid of signals, backoff and gating.
  - Gating, `bool Controller::InputBlocked() const`: retry only when `InputBlocked()` is false. It is true when any of
    these holds:
    - `manager_->logind_locked_hint()`;
    - `manager_->is_locked()`, i.e. Unity's own lock;
    - `!manager_->is_session_active()`.

    When it is true, a pending retry is dropped (`regrab_timeout_.reset()`) and nothing new is scheduled.
  - Kicks: each of these resets the backoff to 100 ms and tries at once if the dialog still lacks a grab:
    - `logind_locked_hint.changed(false)`;
    - `is_session_active.changed(true)`;
    - `manager_->unlocked`;
    - `WindowManager::screen_ungrabbed`;
    - a repeated `Show()` for the visible view.

    The connections use `sigc::mem_fun(this, ...)` on the `sigc::trackable` Controller.
  - Backoff otherwise: a one-shot `glib::Timeout`, 100 ms doubling to a 2000 ms cap. It continues at the cap while the
    dialog is visible, lacks a grab and is not blocked. Each tick re-arms by replacing `regrab_timeout_` from its own
    callback. That is safe because `~Source` clears `callback_data_->self`, and GLib frees the callback data after
    dispatch (GLibSource.cpp:33-38, 115-129). The callback then returns false.
- **Only the missing grab is asked for.** `TryGrabInput()` calls `GrabPointerAdd` only if
  `!wc.IsInPointerGrabStack(area)`, and `GrabKeyboardAdd` only if `!wc.IsInKeyboardGrabStack(area)`. This means no
  duplicate stack entries and no `end_keyboard_grab` re-sent.
- **Focus after a late keyboard grab.** When the keyboard grab is newly obtained anywhere other than Show's first try
  (a tick, a kick, or the early return), the focus step runs again: `view_window_->SetInputFocus()` and
  `SetKeyFocusArea(view_->key_focus_area())`. It does not run when the grabs were already held, so a repeated request
  keeps the user's button focus.
- **Show's first try is unchanged.** It happens at the same point, ungated, and in the same order (pointer, then
  keyboard), so the foreground path makes identical X calls. The gating applies only to retries. Gating the first try
  is not needed, and a stale LockedHint would then block a dialog that works today.
- **"Still wanted".** A retry acts only while `Visible()` holds, the fade direction is FORWARD (Hide reverses it), and
  the window is embedded. `Hide()` and `CloseWindow()` reset `regrab_timeout_`. The member is declared after
  `view_window_`, so it is destroyed first.
- **Known limit.** `PluginAdapter::IsScreenGrabbed` can drop the X keyboard grab while nux still lists the dialog on its
  stack. This retry does not detect that. It was not observed here and stays out of scope.
- **Target additions:**
  - count compiz's XGrab* calls per second: 0 while locked with the dialog pending, backoff to the cap while grabtest
    holds a grab (a `hold N` mode);
  - latency from light-locker's XIUngrabDevice to Unity's XGrab -> 0;
  - one away run through a real greeter login;
  - a repeated request after the unlock, with Enter;
  - lockfg: no attempt while LockedHint is yes;
  - grabtest 0/0 after Escape;
  - Logout(0) while a retry is pending;
  - whether the 12 Remove pairs after Show also appear in fg.
- Not changed by this revision: the private check of a Show while Unity's own shields hold the grab. It needs Unity's
  lockscreen (not light-locker) and predates this patch; it is noted for C privately, not in the card.
