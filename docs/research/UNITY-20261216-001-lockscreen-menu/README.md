# UNITY-20261216-001: lock screen panel session menu does not open

Symptom, from UNITY-20261214-003: on Unity's own lock screen, the session indicator was highlighted but its menu did not
open, even on repeated clicks. Other indicators' menus did open, and indicator-session's `desktop_lockscreen` menu model
was exported complete. An unlock and a new lock cleared it. It was seen twice, both times on unity +unity21:
- -003 logs/59 (about 1 in 80 openings on that build);
- the -003 live check.
Both times it was the first lock after the boot's first greeter trip, returned from with `loginctl unlock-session` +
`chvt 7`.

## 1. Reproduction attempts (2026-12-18, target2 from Clean-2, live archive)

Stack: unity +unity22, indicator-session +unity2 (logs/01-setup.txt), test user t003u2, light-locker not running (Unity
locks). Observers, all passive: dbus-monitor on `com.canonical.Unity.Panel.Service` and the journals. No probes and no
keymap options in any of these runs. Scripts: `fix/cell.sh`, `fix/observe.sh`, `fix/bootf.sh`. Counted runs had their
start conditions checked: session at least 60 s old, VT 7 unlocked, LockedHint=yes before each click, greeter trip
completed.

| cell | what | unity | result | logs |
|---|---|---|---|---|
| A | -003 order (trip, unlock-session + chvt 7, lock, 5 s, click); greeter c1 reused after run 1 | +unity22 | open 10/10 | logs/10 |
| B | same, return by logging in through the greeter (user path); fresh greeter every run | +unity22 | open 10/10 | logs/11 |
| F | one cell-A run per cold boot: first greeter X server of the boot (lightdm X servers 1 → 2) | +unity22 | open 5/5 | logs/20-25 |
| F | the same, all five unity binaries pinned to +unity21 from the archive (logs/30, sha256 = pool, dpkg -V clean) | +unity21 | open 5/5 | logs/31-35 |

Total: 0 failures in 30 counted runs.

Every click showed ShowEntry, then EntryActivated with LockScreenPanel geometry, and EntryActivated("") on close. The
panel service logged no warnings.

Not counted, all on the tester's side:
- the first attempt at cell A found no session because the loginctl column was wrong; nothing was locked or clicked;
- cell F boot 4 ran while unattended-upgrades was computing. That run is counted: its preconditions held. Nothing was
  installed: the shutdown hook stopped it and dpkg is clean (logs/24). From then on, the apt-daily timers were disabled
  for the test boots.

target2 was restored to Clean-2 and checked in the guest afterwards (logs/39).
