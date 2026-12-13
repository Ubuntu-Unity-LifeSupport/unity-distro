# light-locker: stock package aborts at session start under Unity (UNITY-20261212-016)

```yaml
task: UNITY-20261212-016
package: light-locker 1.8.0-3ubuntu4 (stock, in the Clean-2 snapshot); live is 1.8.0-3ubuntu4+unity6
status: ALREADY_FIXED in our archive since 1.8.0-3ubuntu4+unity1 (d/p/0003); upstream bug LP #2038808
```

## What was seen

- target-desktop-2, 2026-12-12: `/var/crash/_usr_bin_light-locker.1000.crash`, SIGABRT, `/usr/bin/light-locker`,
  stock 1.8.0-3ubuntu4.
- The crash came at 13:01:11Z, at the first session start after a Clean-2 restore, before our archive was added. It
  was found during the UNITY-20261212-003 live check.

## Analysis (passive: the core read with gdb on target2)

- **The abort:** `g_error()` in `src/gs-listener-dbus.c` with the message "session_id is not set, is /proc mounted
  with hidepid>0?", reached from `main()` → `gs_monitor_new()` → the listener's init.
- **The cause:** light-locker looks up its session by asking logind for the session of its own PID.
  - On Ubuntu Unity 26.04 the session manager runs as the systemd user service `unity-session.service`. It starts
    light-locker from `/etc/xdg/autostart/light-locker.desktop`, so light-locker runs outside any session scope.
  - It has no `XDG_SESSION_ID` there either.
  - The lookup fails, and `init_session_id()` aborts. This happens at every login with the stock package.
- **Public bug:** [LP #2038808](https://bugs.launchpad.net/ubuntu/+source/light-locker/+bug/2038808).

## Fix

Fixed in our archive since light-locker 1.8.0-3ubuntu4+unity1 (2026-09-23):
`d/p/0003-Follow-the-user-s-display-session-outside-a-session-.patch`. When the PID lookup fails, it falls back to
the user's display session as logind records it. The live version is +unity6.

## Lock safety

No bypass. With the stock package, light-locker never runs under Unity, and Unity's own lock screen handles locking.
`loginctl lock-session` locked the session in the UNITY-20261017-003 tests with light-locker stopped.

## Note for testers

Clean-2 carries the stock light-locker, so this crash report appears at the first boot after every restore, until the
live repository is added.
