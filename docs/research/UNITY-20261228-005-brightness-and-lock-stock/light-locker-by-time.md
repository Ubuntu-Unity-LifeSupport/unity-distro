# light-locker alone: does it lock by time on unmodified Ubuntu 26.04?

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
- **R5** (added 08:05Z, after the first run of R1 and R3, before any R2 or R5): S1 with unity-settings-daemon's power plugin switched off by its own key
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

None yet.
