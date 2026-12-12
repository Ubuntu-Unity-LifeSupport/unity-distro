# Design Challenger, round 1 (2026-12-12)

An ephemeral general-purpose subagent, read-only.

VERDICT: REVISE

- The root cause is supported by logs/05-bt-away2.txt: light-locker's XIGrabDevice, Show's XGrab* returning 1, then
  light-locker's XIUngrabDevice with no later XGrab*. Neither X focus nor input window mapping tells the two cases apart.
  The live nux matches the nux-u2 grab code. The layer is right: shutdown/SessionController.
- Gap: a return through a real greeter login is not yet tested.

Blocking:
1. An unbounded 100 ms timer is the wrong mechanism. It wastes wakeups while locked, and it could take a grab while the
   session is locked. Use a hybrid instead:
   - no retry while locked or inactive;
   - kick on LockedHint false, Active true, screen_ungrabbed, or a repeated Show;
   - otherwise back off from 100 ms to a 2 s cap.
2. GrabPointerAdd/GrabKeyboardAdd return early only when the area is at the top of the stack. Otherwise they push
   duplicates. Ask only for the missing grab (IsInPointerGrabStack/IsInKeyboardGrabStack).
3. Redo the focus step after a late keyboard grab on every path (tick, kick, early return), but not when the grabs were
   already held.

Non-blocking:
- Lifetimes are fine: reset in Hide and CloseWindow; declare the member after view_window_; connections are trackable.
- A partial grab is acceptable.
- Unity's own lock hides the dialog (unityshell.cpp:3874-3875).
- IsScreenGrabbed is a known limit.
- The extra Remove pairs: check them in fg.

Tests: a unit test of the real grab is not practical. Target checks: wakeups, latency, a real greeter login, a repeated
request with Enter, lockfg, a clean grab state after Escape, and Logout(0) while a retry is pending.
