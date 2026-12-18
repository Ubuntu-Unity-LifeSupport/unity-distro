# UNITY-20261214-004: a notification sent while the screen is locked is not shown after unlock

Report: on published unity +unity19, a notification sent while the screen was locked did not appear after unlock in 2
of 3 runs.

## 1. Reproduction (2026-12-18, target2 from Clean-2)

Stack: the live archive (unity +unity22), and notify-osd 0.9.35+20.04.20191129-3 and libnotify-bin 0.8.8-1 from
resolute (logs/01-setup.txt). The apt-daily timers were disabled for the test boots. Each run used `fix/notify.sh`:
- lock with `loginctl lock-session`, then wait 5 s;
- `notify-send -u URGENCY`, then wait 3 s, then unlock;
- count notify-osd's visible windows 1 s and 6 s after unlock.
dbus-monitor recorded `org.freedesktop.Notifications` and the `org.gnome.ScreenSaver.GetActive` calls (`logs/*-dbus.txt`).

| boot | locker (`org.gnome.ScreenSaver` owner) | normal | low | critical | unlocked control |
|---|---|---|---|---|---|
| 1, 17:57:48Z | light-locker | not shown 3/3 | not shown 1/1 | shown 1/1 | shown 2/2 |
| 1 | Unity (compiz), light-locker stopped | not shown 2/2 | not shown 1/1 | shown 1/1 | shown 1/1 |
| 2, 18:07:14Z | light-locker | not shown 3/3 | - | shown 1/1 | shown 1/1 |

It reproduces every time: a non-critical notification sent while locked never appears, with either locker. A critical
one does appear, and it is still on screen after unlock. (Boot times are UTC; the logs carry the guest's local time,
UTC+2.)

## 2. Where it is lost: notify-osd drops it on purpose

- In every run, notify-osd (pid 2149, bus name :1.39) received the `Notify` call. It then called
  `org.gnome.ScreenSaver.GetActive`. The reply was `true` in all 9 locked runs (n1-n3, l1, k1, u1-u4) and `false` in
  the control (logs/12).
- No `NotificationClosed` signal followed for any dropped notification.
- The code: `src/display.c`, `stack_layout()`. When `dnd_dont_disturb_user()` is true and the bubble is not urgent,
  it deletes the bubble from the stack list and unrefs it. The bubble is gone, not queued.
- `src/dnd.c` makes "do not disturb" true when any of these holds:
  - `org.gnome.ScreenSaver.GetActive` is true (light-locker or Unity's lock screen while locked);
  - xscreensaver is active;
  - idle is inhibited;
  - one fullscreen window is present;
  - online presence is "dnd".
- So it is neither Unity's lock screen suppressing the bubble nor an expiry timer running while it was hidden. The
  bubble was never created on screen.

The earlier "2 of 3" fits this. A notification sent before GetActive turns true (just before the lock completes), or
a critical one, is shown. That run's record does not say which it was.

## 3. Upstream and Ubuntu

From a delegated read-only search: the git-ubuntu import of notify-osd, the Launchpad API, and the Wayback copy of
wiki.ubuntu.com/NotifyOSD.

**Intended in code.**
- 0.8-0ubuntu2 (Feb 2009) already defines "screensaver active or screen locked → do not disturb".
- 0.9.6-0ubuntu1 (19 Mar 2009) added the real GetActive check, and the discard of non-urgent bubbles in
  `stack_layout()`.
- The discard code has not changed since, up to 0.9.35+20.04.20191129-4 (the next Ubuntu series, Debian sid).
  Resolute's -3 carries only a build fix.
- notify-osd's author described the suppression as intentional (LP #428509, 2009).

**The spec is not consistent.**
- The NotifyOSD spec's "Do not disturb mode" section says non-critical notifications "should be queued as normal" and
  shown when the inhibition ends.
- Its queue section says they are discarded after 30 s.
- For messages left while away, it asks for a separate "While You Were Out" dialog.
- The code does none of these.

**No report.** No Launchpad bug covers "lost while locked". Related bugs: LP #428509 (DND design, In Progress since
2009), #372789, #1440825.

**No variant queues.** No fork, Debian version or Ayatana variant queues notifications during lock instead of dropping
them.

**For comparison, other daemons:**
- GNOME Shell holds notifications in its queue while locked and shows them after unlock.
- dunst holds them while paused.
- xfce4-notifyd keeps them in its log.

## 4. Assessment

The loss is notify-osd's designed do-not-disturb behaviour, present in every version. Ubuntu Unity inherits it
unchanged. Showing these notifications after unlock would be a behaviour change in notify-osd, not a bug fix: queue
non-critical bubbles while GetActive is true, then lay them out when it turns false.

Side finding: the dropped notifications get no `NotificationClosed` signal. The freedesktop notification spec expects
one for every closed notification, so a client waiting for it waits forever. It is low impact and recorded here only.
