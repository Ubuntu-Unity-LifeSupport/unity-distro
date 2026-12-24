# UNITY-20261129-004: what the screen shows between light-locker's lock and the greeter (K3 of UNITY-20261017-005)

Agent A, target `target-desktop`, 2026-11-29 (times EET, UTC+2). Measurement only.

```yaml
task: UNITY-20261129-004
title: 10-12 s between LockedHint=yes and LightDM's greeter after a lock - is the session visible or usable?
result: no. light-locker covers the screen at once, and the cover holds the keyboard. The 10-12 s are the time light-locker's own cover is shown ("you will be redirected to the unlock dialog in a few seconds") before LightDM switches to the greeter. Before the cover is painted, the session can still show for under ~1.7 s; the exact bound was not measured.
```

## Stack

- target-desktop restored from Published-stack-2026-10-08, full-upgrade from the live repository, cold boot at
  19:20.
- light-locker 1.8.0-3ubuntu4+unity5, unity +unity14, unity-settings-daemon +unity16, cinnamon-session +unity8,
  libgtk-nocsd0 +unity6.
- idle-delay 300; lock-enabled true, lock-delay 0.
- light-locker owned both ScreenSaver names after the boot. xdotool was installed for the checks.

## Method

A marker window is put on screen before each lock: an xterm showing "K3 MARKER / SESSION CONTENT" in large type.
The lock is `loginctl lock-session <session>`.
- **`k3.sh`** (runs `s0`, `s1`, `s2`, `s2b`): samples VT and LockedHint every 0.5 s, and records the system-bus
  `LockSession` and `SetLockedHint` calls.
- **`k3b.sh`** (runs `t1`, `t2`): samples every 0.1 s for 4 s, then every 0.5 s. Each sample has VT, LockedHint and
  the number of *viewable* light-locker windows (`xdotool search --onlyvisible --class light-locker`). Outside a
  lock light-locker has 1 window that is not viewable.
- **Screens:** host-side VirtualBox screenshots (`screens/`). Their timestamps are the host's, in whole seconds;
  the guest clock was set from builder at 17:15 UTC.

## Results

| run | session | lock call | LockedHint yes | light-locker cover | LightDM LockSession / VT 8 |
|---|---|---|---|---|---|
| s0 | first login of the boot (session 4) | 19:23:07.453 | 19:23:07.494 (SetLockedHint) | screens at 19:23:09-11 show the cover | 19:23:19.495 (+12.0 s) |
| s1 | second login in the same boot (`systemctl restart lightdm`, session 12) | 19:26:09.813 | 19:26:09.860 | screens at 19:26:15-20 show the cover; then a text console during the VT switch (`s1-192620-vt-switch.png`) | 19:26:21.322 (+11.5 s) |
| s2 | session 12 after `unity --replace` | 19:28:00.392 | 19:28:00.444 | all screens (19:27:57-28:00) were taken before the lock (marker shown) | - |
| s2b | the same | 19:28:28.616 | 19:28:28.651 | screens labelled 19:28:28 and two labelled **19:28:29 still show the marker** | - |
| t1 | the same | 19:30:15.994 | 19:30:16.030 | viewable at the first sample after the call, 19:30:16.186 | VT 8 at 19:30:26.390 (+10.4 s) |
| t2 | the same | 19:30:41.697 | 19:30:41.716 | viewable at 19:30:41.709 (+0.02 s); screens at 19:30:44 show the cover | - |

Erratum, 2026-12-24 (UNITY-20261224-003): the "lock call" times of all rows and the sample times of t1 and t2
("viewable at", "VT 8 at") were printed by `date +%T.%3N`, which on target drops the leading zeros of the fraction;
such a time is right or up to 0.9 s later than the true one, and which of them is wrong cannot be told. So the
"+0.19 s" of t1 may really be +0.02 s, and the differences to the lock call are uncertain by up to 0.9 s. The
LockedHint times come from dbus-monitor and are not affected. The conclusion of this record does not rest on these
differences: it rests on the host's screenshots, which are in whole seconds.

- **The 10-12 s.** light-locker shows its own full-screen cover on VT 7 the moment it locks. The cover says
  "Сессия заблокирована. Вы будете перенаправлены на диалог разблокировки автоматически в течение нескольких секунд"
  ("Session locked. You will be redirected to the unlock dialog automatically in a few seconds").
  - About 10-12 s later LightDM switches to the greeter on VT 8.
  - This is the same in the first login of a boot (s0, +12.0 s), so it is not specific to a second login or to
    `unity --replace`.
  - In UNITY-20261017-005, c1c and g2b reached the greeter sooner (1.5-3 s); why was not looked at.
- **Input.** With the cover up (VT 7, LockedHint yes, cover viewable), keystrokes sent to the marker terminal did not
  arrive. "before" and "after" (typed before the lock and after the unlock) arrived; "duringcover" did not
  (console output, run after t2). The cover holds the keyboard.
- **Before the cover is painted.**
  - In the guest, the cover is viewable 0.02-0.19 s after the lock call (t1, t2), at the time LockedHint turns yes.
  - In s2b two host screens labelled 19:28:29 still show the session, 0.35 s or more after LockedHint turned yes if
    the host and guest clocks agree. Their offset was not measured, and "viewable" does not mean painted.
  - The earliest host screen showing the cover after a lock call is at +1.6 s (s0); none between +0.4 and +1.6 s
    was taken.
  - So the session can stay visible for some part of the first ~1.7 s after the lock call. The exact time was not
    measured.

## Conclusion

The 10-12 s gap is not a privacy issue: during it the screen shows light-locker's cover, and the cover takes the
keyboard. What remains is the usual delay between a lock request and the cover being painted, under ~1.7 s here, not
bounded more exactly. This card does not file it as a defect.

## Files

`k3.sh`, `k3b.sh`, `runs/<run>/{trigger.txt,samples.txt,system.log}`, `screens/*.png`.
