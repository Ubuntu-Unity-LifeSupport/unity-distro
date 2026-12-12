# UNITY-20261017-008: a11y toggle while Unity's own lockscreen is up - LockedHint after unlock

Agent A, target `target-desktop`, 2026-12-12. Outcome: **NOT_REPRODUCED** on the live stack (unity +unity18).

## The report

UNITY-20261017-004 (unity +unity14, the lock stand-down of UNITY-20261008-006) listed as a known gap, from review:
an a11y toggle (screen reader or on-screen keyboard, which switches Unity's lockscreen into "legacy" mode) while
Unity's own lockscreen is up leaves logind's `LockedHint` at yes after Unity's unlock, and idle actions are skipped
while it is set. Unity's own lockscreen is the locker only when light-locker is not running (it ended, or did not
start; UNITY-20261017-005 K1).

## Stack

- target-desktop, live repository; full-upgrade on 2026-12-12 (`target-upgrade.txt`): unity
  7.7.1+26.04.20260306-0ubuntu3+unity18, light-locker 1.8.0-3ubuntu4+unity6, unity-settings-daemon +unity18,
  cinnamon-session 6.4.2-1+unity11. Then `systemctl restart lightdm` (autologin, session 307): compiz started after the
  upgrade, no deleted library mapped (only `memfd:xshmfence`).
- Target clock synchronised (NTP on, chrony) for these runs; the times in `runs/` are EET (UTC+2), as recorded.

## Method

`lk.sh` is UNITY-20261017-005's recorder (output directory renamed): state before and at t+2/5/12 s (VT, `LockedHint`,
Active, IdleHint, Unity's `IsLocked`, `org.gnome.ScreenSaver` GetActive and owner), session and system D-Bus
monitors, journal. One directory per step in `runs/`.

| step | trigger | state at t+12 s |
|---|---|---|
| r1 | `pkill -x light-locker` | owner of org.gnome.ScreenSaver: compiz (Unity), LockedHint no |
| r2 | `loginctl lock-session 307` | Unity locked (`IsLocked` true), LockedHint yes, VT 7 |
| r3 | screen reader on (`org.gnome.desktop.a11y.applications screen-reader-enabled true`) | unchanged: locked, LockedHint yes |
| r4 | screen reader off | unchanged |
| r5 | `loginctl unlock-session 307` | unlocked, **LockedHint no** |
| r6, r7 | lock; screen reader on while locked | locked, LockedHint yes |
| r8 | unlock with the screen reader still on (legacy mode) | unlocked, **LockedHint no** |
| r9 | screen reader off | unchanged, LockedHint no |
| r10, r11 | lock; on-screen keyboard on while locked | locked, LockedHint yes |
| r12 | unlock with the on-screen keyboard still on | unlocked, **LockedHint no** |
| r13 | on-screen keyboard off | unchanged |

In r5, r8 and r12 the system bus shows logind's `Unlock` signal and, about 0.4 s later, `SetLockedHint(false)` from
the same session-bus client in all three (`system.log`); with light-locker ended, the only writer of the hint in this
session is Unity. Its unique name was not mapped to a PID during the run.

A first `loginctl lock-session` without a session id (r2 before the rerun) locked nothing: run over ssh, it addresses
the ssh session. The rerun names session 307.

## Code (unity +unity18, `cc3e71e9`)

- `GnomeManager::Impl::SyncLockedHint()` (`UnityCore/GnomeSessionManager.cpp`): when Unity does not write the hint
  (legacy mode or another owner) it still clears a "locked" it wrote itself, once unlocked.
- `DBusManager::Impl::SetNameState()` / `SyncWritesLockedHint()` (`lockscreen/ScreenSaverDBusManager.cpp`): Unity keeps
  writing the hint while it is locked, whoever owns the name (`writes_locked_hint = OWNER || is_locked`). In +unity14
  (`a97045b1`) it was `OWNER` only; the `|| is_locked` part came with `0d73cfae` and `77799c4e` (+unity15/16).
- Unlocking with the password on Unity's lockscreen emits the same `unlock_requested` as logind's Unlock
  (`lockscreen/UserPromptView.cpp:490`, `UnityCore/GnomeSessionManager.cpp:264`), so the password path ends in the
  same handler; it was not typed in these runs.

## Not covered

- Password unlock typed on the lockscreen (same signal path, see above).
- Whether +unity14 itself showed the gap: not re-measured; the target runs the live +unity18.

## Target afterwards

`systemctl restart lightdm` again: new session, light-locker owner of `org.gnome.ScreenSaver`, LockedHint no, screen
reader and on-screen keyboard settings false, the run directory and recorder removed (`target-after.txt`).
