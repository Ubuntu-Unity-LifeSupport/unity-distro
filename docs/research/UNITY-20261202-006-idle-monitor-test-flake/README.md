# UNITY-20261202-006: flaky test-idle-monitor-dbus

`test-idle-monitor-dbus` of unity-settings-daemon failed in about one run of twenty: an idle watch did not fire
within 3 s. Two of three `sbuild` runs of +unity18 hit it.

**Cause:** a race in the X server's IDLETIME counter (UNITY-20261210-001), not in the daemon. It is also there with the
published +unity17.

**Fix:** `reset_idle()` in the test waits 20 ms after the reset (u-s-d +unity18, commit 5abe2f3). Test only; the daemon
is not changed. Design Challenger: APPROVE.

## Evidence

1. Series without a terminal, 10 of 10 checks printed in every run (`runs-result.txt`): +unity17 passed 39 of 40,
   +unity18 passed 37 of 40. The two versions differ only in a .desktop line and the changelog.
2. Pure X11 probe, no u-s-d code, Xvfb 21.1.22-1ubuntu1.3+unity2, alarm at 300 ms, the client then sends nothing.
   "Late" means it arrived only after one NoOperation. No alarm was lost in these runs.

   | Case | Late |
   |---|---|
   | alarm created right after the reset (`par.log`) | 14 of 360 |
   | alarm created 20 ms after the reset (`par.log`) | 0 of 360 |
   | right after the reset, repeated (`par2.log`) | 8 of 360 |
   | same, one NoOperation 100 ms after creation (`par2.log`) | 0 of 360 |
   | alarm made beforehand, only the counter reset (`par2.log`) | 1 of 360 |

3. 100 runs of each test, the old one first, not interleaved (`cmp.log`): old 95 passed, new 100 passed.
4. target-desktop with +unity17, unlocked idle desktop, idle-delay 0 during the measurement
   (`target-measurements.txt`): the longest gap between Xorg wakeups was 60.0 s in 400 s, 11 gaps were over 15 s. After
   each of 20 real inputs (shift key or a 1 px mouse move through uinput) Xorg woke again 5 to 509 ms after the input.

## Reading of the cause

From `Xext/sync.c`, not instrumented and not proven. Right after a reset the upper bracket can still be 1 while the idle
time is already 1 ms or more. `IdleTimeBlockHandler` then finds no true trigger and returns without a timer, and the
server sleeps until something else wakes it. That wakeup recomputes the brackets. This fits the late rounds, including
one with a non-zero counter and the one with an alarm that already existed.

## Effect on users

No user-visible delay is expected, based on:

- the window is right after user activity, Xorg on target woke again within about 0.5 s after 20 of 20 inputs, and one
  wakeup before the timeout was enough in the probe. This is one VM and two input types;
- the lock itself: light-locker counts down with a GLib timeout (5 s after the screensaver starts, then 1 s) and does
  not use IDLETIME. u-s-d's 15 s blank can start before the lock, but does not delay it.

"X wakes often enough" is not an argument: the 60 s gap is longer than the short timeouts. That was the first reasoning
here, and it was wrong. The short ones are 15 s (blank with the screensaver active, dim on a low battery); dim and the
sleep warning can go down to 10 s with short settings, and the sleep timeout has no lower limit (default 1200 s).

What can make a lock late is the session's idle-delay watch (cinnamon-session presence, 300 s by default), which starts
the screensaver. For timeouts of minutes, a wakeup anywhere before the timeout repairs the alarm. An idle-delay below
60 s rests on the 20 of 20 alone.

In an inactive session `idle_set_mode()` returns early; the watches themselves are cleared only when `idle_configure()`
next runs.

All of this is from the code, not traced at run time.

## Not measured

- the screensaver active before the greeter appears, dim on a low battery, the idle-delay watch end to end;
- real hardware. In a VM `idle_set_mode()` returns early, so target never blanks, dims or sleeps through u-s-d.

Further possible effects of the X server race are tracked in UNITY-20261210-001.

## Discarded

- 47 runs of the test under tmux: `timeout` puts its child in a background process group and `xvfb-run` was stopped when
  it touched the terminal, so no check ran. `runs.sh` is now started without a terminal and aborts if a run prints no
  check.
- A measurement on target that mixed the PIDs of two Xorg servers, and one that ran after the session had locked.
