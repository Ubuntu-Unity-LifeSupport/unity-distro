# UNITY-20261017-005: lock coverage of light-locker +unity5 with unity +unity14 on target, 2026-11-29

Agent A, target `target-desktop`. Measurement only; no package changes. Findings are board candidates, not fixes.

```yaml
task: UNITY-20261017-005
title: target coverage of the delegate-mode locker (UNITY-20261008-006) - DPMS, lid, guest, switch-user, a second login, and UNITY-20261017-004's untested cases (takeover while locked, compiz restart, a11y toggle while locked)
result: every case that can run on this VM ends locked through light-locker (or Unity when light-locker is gone) as designed; lid and guest cannot be run here; candidates K1, K2, K3
```

## Stack

- target-desktop, live repository (InRelease Date 2026-11-29 12:47:43 UTC), full-upgrade, cold boot at 17:57
  (EET, UTC+2; all times below are EET, as in the recordings).
- light-locker 1.8.0-3ubuntu4+unity5, unity 7.7.1+26.04.20260306-0ubuntu3+unity14, unity-settings-daemon +unity16,
  cinnamon-session +unity8, libgtk-nocsd0 4.8-1+unity6, lightdm 1.32.0-6ubuntu4+unity2 (autologin `mike`).
- Settings at the start:
  - org.gnome.desktop.session idle-delay 300;
  - org.gnome.desktop.screensaver lock-enabled true, lock-delay 0, user-switch-enabled true;
  - apps.light-locker lock-after-screensaver 5, lock-on-suspend true, lock-on-lid false.
- After the cold boot light-locker owned both org.gnome.ScreenSaver and org.freedesktop.ScreenSaver.

## Method

`lk.sh NAME [SECONDS] -- TRIGGER` writes `runs/NAME/`:
- `state.txt`: VT, LockedHint, Active, IdleHint, Unity's `IsLocked`, org.gnome.ScreenSaver `GetActive` and owner,
  and DPMS. Taken before the trigger and at t+2/5/12 s, or at quarters of SECONDS.
- `session.log`: dbus-monitor of the ScreenSaver interfaces and com.canonical.Unity.Session.
- `system.log`: login1 Session and LockSession/UnlockSession.
- `journal.txt`.

This is the format of UNITY-20261008-006's runs. Unlocking uses `sudo loginctl unlock-session` and `chvt 7`.
D-Bus senders are mapped by analogy where the recording has no PID for them (in c1c: :1.48 cinnamon-session,
:1.58 light-locker; in the second login light-locker's `SetLockedHint` comes from :1.331). While the greeter is on
VT 8, Unity does not answer (UNITY-20261017-002: compiz is suspended at VT leave). Its
`IsLocked` reads `n/a`, and before the 3 s limit was added some samples took about 30 s (c1c, g3).

## Results

| run | case | result |
|---|---|---|
| c1, c1b | DPMS `xset dpms force off` / `on`, idle-delay 0 | light-locker's screensaver went active (`ActiveChanged true`, GetActive true) and inactive again on `force on`. Not locked in 20 s: with idle-delay 0 the session never goes idle, so Unity never asks for the lock |
| c1c | DPMS `xset dpms force off`, idle-delay 300 | `ActiveChanged true` at 18:03:58.27. 5.0 s later (the same as light-locker's lock-after-screensaver 5; not explained) cinnamon-session sets IdleHint, and Unity sends `SetActive`, `LockRequested` and `Lock` to light-locker, which locks (SetLockedHint 18:04:03.41). LightDM `LockSession`, greeter on VT 8. The lock comes from Unity's settings (lock-enabled, lock-delay 0), not from light-locker's own timer, which UNITY-20261008-006's 0008 does not arm in a Unity session |
| - | lid close | **not runnable**: the VM has no ACPI lid device (no `/proc/acpi/button`, no "Lid Switch" input device) |
| c3 | guest session (`dm-tool switch-to-guest` with the seat path) | **not runnable**: LightDM answers "Failed to switch to guest". No guest-session package or guest-account script is installed |
| c4 | switch user (`dm-tool switch-to-greeter` with `XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0`) | LightDM `LockSession`, light-locker locks (one SetLockedHint), greeter on VT 8 within 2 s. `dm-tool` from the session environment alone fails: compiz's and light-locker's environments have no `XDG_SEAT_PATH` |
| g3, g3b, g3c | screen reader on, then off, while locked by light-locker | Nothing changes while locked: owner light-locker, LockedHint yes, no lock or unlock calls. After the unlock: LockedHint no, Unity `IsLocked` false, GetActive false (whether orca exited is not in the recordings). g3b's monitors were not stopped: its session.log/system.log run on to about 18:24, and its t+10/t+20 samples overlap g3c's unlock. UNITY-20261017-004's known gap (LockedHint left `yes`) concerns Unity's own lockscreen; that is UNITY-20261017-008 and was not run here |
| g1a | light-locker ended (SIGTERM, before the recording; its environment saved first, not kept here); `loginctl lock-session` | compiz (Unity) became owner of org.gnome.ScreenSaver and locked itself (`IsLocked` true, LockedHint yes) |
| g1b | light-locker started again (same environment) while Unity is locked | light-locker exits at once: "хранитель экрана уже запущен в данной сессии" ("the screensaver is already running in this session"). Unity stays locked and keeps the name |
| g1c, g1d | unlock (logind), then light-locker started again | Unity unlocks on logind's Unlock. light-locker exits again with the same message; Unity keeps org.gnome.ScreenSaver (**K1**) |
| c5, c5b | a second login in the same boot (`systemctl restart lightdm`, autologin again, session 40) | light-locker owns org.gnome.ScreenSaver; org.freedesktop.ScreenSaver is owned by unity-settings-daemon's proxy (the start order seen in UNITY-20261008-006). `loginctl lock-session 40`: logind Lock at 18:19:03.49, light-locker `ActiveChanged`/`SetLockedHint` at 03.52, but LightDM's `LockSession` (greeter) only at 18:19:15.57, +12.1 s (**K3**); unlock clean |
| g2a | `unity --replace` while unlocked | The new compiz loads 1.5 s after the trigger (journal, compiz[12975] 18:19:50.57). Right after the 60 s run: light-locker owner of org.gnome.ScreenSaver, queue light-locker then compiz (from the console, not in the recording) |
| g2b | Unity's `Session.Lock` after the replace | Unity `LockRequested`, then `Lock` to light-locker; light-locker locks |
| g2c, g2d | `unity --replace` while locked by light-locker | Nothing happens while the greeter is up: compiz keeps its PID and `unity --replace` waits. After the unlock the replace completes (new compiz 3 s later) |
| g2e | lock after that | Queue again light-locker then compiz (console). `loginctl lock-session`: light-locker `SetLockedHint` 18:24:23.20, LightDM `LockSession` 18:24:33.44, +10.2 s, with state at t+2/t+5 `VT 7 LockedHint yes Active yes` (**K3**) |

## Candidates for the board (not fixed)

- **K1 (low):** once light-locker has ended in a session, it cannot come back for the rest of that session.
  - Unity takes org.gnome.ScreenSaver from the queue (it owns it with REPLACE and without ALLOW_REPLACEMENT,
    `ScreenSaverDBusManager`). A starting light-locker checks in a Unity session whether org.gnome.ScreenSaver
    already has an owner (`screensaver_is_running`, `dbus_bus_name_has_owner`) and exits with "screensaver already
    running in this session" before it requests any name. The recorded message is that one.
  - Locking keeps working, with Unity's own lockscreen. So there is no unlocked gap, but the session uses the other
    locker until the next login.
  - The same is expected if light-locker crashes (not measured).
  - Whether light-locker should be able to take over then (Unity allowing replacement while unlocked, or light-locker
    queueing) is a design question. -006 decided to leave the name order as is.
- **K3 (to check):** in c5 (second login) and g2e (after a `unity --replace`), light-locker reported the lock
  (`SetLockedHint`) 10-12 s before LightDM switched to the greeter. During that time state.txt shows VT 7 with
  LockedHint yes. In c1c (3.0 s) and g2b (1.5 s) the same step was quicker. c4 is not comparable: there LightDM's switch starts the
  lock, so `LockSession` comes first. What the screen showed in those 10-12 s was not
  recorded. If it is the unlocked desktop, a session reported locked would be usable for that time.
- **K2 (to check):** compiz runs with libgtk-nocsd preloaded, from the session's `LD_PRELOAD`. 3 s after each
  compiz start it has a child process `/lib64/ld-linux-x86-64.so.2 /usr/lib/x86_64-linux-gnu/libgtk-nocsd.so.0
  /usr/bin/compiz` with an empty `LD_PRELOAD`, seen for both compiz started by `unity --replace`.
  - This looks like GTK-NoCSD's crash handler (it restarts an application that crashes).
  - If so, a compiz crash could be restarted both by it and by the session (see UNITY-20261017-001, unity-session
    AutoRestart).
  - Not measured: whether it appears for the compiz the session starts at login, what it does when compiz crashes,
    and whether gtk-nocsd should be in compiz at all.

## Not covered

- Lid close and the guest session cannot be run on this VM (above).
- Unity's own lockscreen with a screen reader toggle is UNITY-20261017-008.
- Suspend was not repeated here; it is covered in UNITY-20261008-006 (and the VM suspend limit of 5 min applies).

## Files

`lk.sh`, `runs/<name>/` for each run above, `runs/ll-restart*.log` (light-locker's output in g1b/g1d),
`runs/unity-replace*.log`.
