# light-locker alone: does it lock by time on unmodified Ubuntu 26.04?

**Answer: no.** The program is alive and can lock, but the signal it waits for does not come: unity-settings-daemon's power plugin sets the X screen saver's timeout to 0.

**The simplest check, no tools needed:** run `xset q` in a terminal right after the login and again three minutes later. "Screen Saver: timeout" is 600 first and then 0.

Part of UNITY-20261228-005. The states, the rows and the table for judging were written before the first run (2026-12-29); results are added below them.

**Question:** with light-locker RUNNING on plain Ubuntu 26.04, does the session lock by time, as "Brightness & Lock" says?

## States

Base: target-desktop-2, snapshot B-stock-updated-2026-12-28 (Ubuntu's packages only), cold start, kernel parameter `gnome.is_vm=0` unless a row says otherwise.

- **S0** plain Ubuntu, light-locker as it is.
- **S1** Ubuntu's own unchanged light-locker, started from the test user's `~/.xprofile`, so inside the login session and not by the session manager's user service. With `--debug`, for its log.
- **S2** our old 1.8.0-3ubuntu4+unity2 (patches 0003 and 0004 only), by the ordinary autostart.

## Rows

Logged every 5 s by a script on the machine: the X screen saver's timeout and state, X's idle time, DPMS, presence, LockedHint, Unity's IsLocked, login screens, VT, light-locker's PID.

- **R1** panel at 60 s, 200 s without input. Two runs each for S1 and S2; S1 once more without `gnome.is_vm=0`.
- **R2** all defaults, 1200 s without input. One run each for S1 and S2.
- **R3** `xset s 60` by hand, 150 s without input. Two runs each for S1 and S2, once for S0 as the control. To give the 60 s room, the row starts right after the settings daemon has reset a marker value (`xset s 500`).
  R3 counts only if the X screen saver is seen to start (state 1).
- **R4** Super+L and `loginctl lock-session`, once each for S1 and S2: the locker works at all.
- **R5** (added 08:03Z, after the first run of R1 and R3, before any R2 or R5): S1 with unity-settings-daemon's power plugin switched off by its own key
  (`com.canonical.unity.settings-daemon.plugins.power active false`, new login), all other defaults, 720 s without input. If the plugin is what resets the X screen saver, its 600 s stay and light-locker locks at about 605 s.

## How the result is judged

| Seen | Meaning |
|---|---|
| S1 locks in R1 or R2 | the lock by time works once light-locker runs; our sentence was wrong |
| S1 locks in R3, not in R1 and R2 | light-locker works, but nothing gives it the signal; both sides are right in part |
| S1 does not lock in R3 although the screen saver started | light-locker has a further fault; read its debug log |
| the screen saver does not start in R3 | the row says nothing about light-locker; repeat it |
| S1 cannot be made to live | say so; S2 alone is judged by the same lines |

## Results

2026-12-29, 07:44Z to 09:13Z; R5 a second time 10:46Z to 10:57Z, R2 a second time 15:13Z to 15:33Z. "Locked" means the login screen or Unity's lock screen in front; one password opened each time.

"Defaults" are Ubuntu's values, set by the script at the start of every boot: panel 300 s, lock on, delay 0. (The base snapshot itself had the panel at "never", left from the rows of 2026-12-28.)

| State | R1: panel at 60 s | R2: defaults, 1200 s | R3: `xset s 60` | R5: power plugin off, defaults | R4: Super+L / `loginctl` |
|---|---|---|---|---|---|
| S0, light-locker aborted | not run (2026-12-28: not locked, README) | not run (the same) | saver starts at 60 s, **not locked** (1) | not run | not run (2026-12-28: Unity's lock screen for both) |
| S1, Ubuntu's own light-locker, alive | **not locked** (2, and 1 without `gnome.is_vm=0`) | **not locked** (2) | saver starts at 60 s, **locked**, login screen seen at 73 s (2) | saver starts at 600 s, **locked** 6 s later, login screen seen at 613 s (2, one of them without `gnome.is_vm=0`) | Unity's lock screen / LightDM's login screen (1 each) |
| S2, +unity2 (0003 and 0004), ordinary autostart | **not locked** (1) | not run | saver starts at 60 s, **locked**, login screen seen at 73 s (1) | not run | not run (2026-12-28: Unity's lock screen / login screen) |

S2 was cut to one run each of R1 and R3 on the day, for lack of time, after S1 had decided the question.

By the table above: **light-locker works, but nothing gives it the signal; both sides are right in part.**

**The signal.** light-locker locks 5 s after the X screen saver starts (`lock-after-screensaver`, default 5). In R1 and R2 the saver never started: its timeout is 600 s after the login, and 0 from the first look of the power plugin on (45 to 85 s into these rows).
A marker of 500 s set by hand was reset to 0 after 77 to 119 s, and the 60 s of R3 were back at 0 120 to 123 s after the row began. So the reset comes every 2 minutes, and a value set by hand does not last.

**Who resets it.** With the power plugin switched off by its own key the 600 s stayed to the end of the row and light-locker locked (R5, 2 of 2). Its code says the same: `gsd_power_enable_screensaver_watchdog` and `disable_builtin_screensaver` in plugins/power/gpm-common.c, every 120 s.

**The session manager is not needed for this way.** Its presence stayed 0 ("available") in all rows, also in R5 and R3 where light-locker locked.

### Three limits

1. The 600 s in R5 are the X server's own default, not the panel's value: the panel stood at 300 s, and nothing happened at 300 s. Without the reset there would be a lock at 10 minutes, not a lock as "Brightness & Lock" says.
2. Switching the plugin off is a test switch and no remedy: the whole power management goes with it.
3. One virtual machine; no real hardware.

### How light-locker was kept alive in S1

| | started by | cgroup | `XDG_SESSION_PATH`, `XDG_SESSION_ID` | result |
|---|---|---|---|---|
| as Ubuntu ships it | the session, which runs as a systemd user service | `user@1000.service/app.slice/unity-session.service` | not set | aborts: "session_id is not set, is /proc mounted with hidepid>0?", in every boot |
| S1 | `~/.xprofile` | `session-N.scope`, the login session | set by LightDM | alive in all 6 boots, finds its session |

In S1 the second, ordinary one still aborted beside it. The living one started early and so owned org.gnome.ScreenSaver and org.freedesktop.ScreenSaver, which compiz and unity-settings-daemon own in S0. In S2 light-locker owns both names as well, with the ordinary start; the results are the same.

### A note, by reading only

In unity-settings-daemon the same watchdog could hand the panel's idle-delay to the X screen saver instead of 0. What that would do beside Unity's own lock is open. Nothing was built or tried.

### Records

[light-locker-by-time/](light-locker-by-time/): for each boot NAME-main.txt (versions, settings, owners of the names, steps) and NAME-ROW.txt (one line every 5 s), light-locker's own log around the locks (locks.txt, times in EET, UTC+2), and the logging script watch.py.
Boots: s0; s1a, s1b, s1c (R2), s1r (R2 again), s1n (without the parameter), s1p (power plugin off); s1q (the same again, 650 s, without the parameter); s2a. light-locker's `--debug` was on in S1, not in S2.
