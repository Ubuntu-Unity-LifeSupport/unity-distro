# UNITY-20261212-021: unity-settings-daemon SIGABRT during a session teardown

Agent A, target `target-desktop`, 2026-12-12. Outcome: **DEFERRED** (rare teardown race, not an upgrade artefact).
Found in UNITY-20261212-018.

## The crash

One apport report: unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu7+unity18, SIGABRT, 2026-12-12 18:11:45 UTC
(`crash-header.txt`; the report with its core dump is kept out of the repository).

## Not an upgrade artefact

The report came half a minute after an in-place full-upgrade of the running session, but:
- the binary is from 2026-12-10 (ExecutableTimestamp); unity-settings-daemon was not in that upgrade;
- the process maps no deleted library (only `/SYSV00000000` and `/memfd:glycin-frame`).

## What happened (`journal-18-11.txt`, `backtrace-thread1.txt`)

- 18:11:42 `systemctl restart lightdm` with the Unity session running; 18:11:43 X `:0` is gone.
- unity-settings-daemon exits 1; its user unit (`/usr/lib/systemd/user/unity-settings-daemon.service`,
  `PartOf=graphical-session.target`, `Restart=on-failure`) is restarted three times while the old session goes down and
  the new one starts. The first two fail with "Unable to initialize GTK+".
- The third (PID 49217, 18:11:44) attaches to the new X server, gets `NotInRunning` from the session manager's
  RegisterClient, and 16 ms later aborts: libdbus reports `arguments to dbus_connection_send_with_reply() were
  incorrect, assertion "connection != NULL" failed`, and libdbus makes such checks fatal.
- Backtrace of the aborting thread, symbolised with our +unity18 dbgsym: `gtk_main` -> `g_main_loop_run` -> libatspi
  dispatch -> `dbus_connection_dispatch` -> libatk-bridge-2.0 -> `dbus_connection_send_with_reply` ->
  `_dbus_warn_check_failed` -> `abort`.

## How often

On target that day: 11 LightDM restarts in 3 boots. Two came with a running session and both gave the restart cycle
of the daemon; one ended in this abort, the other (19:02 UTC) did not. The nine restarts after a logout gave no cycle and
no crash. It needs an abrupt end of a running session (a LightDM restart, an X server crash) and a timing window. A
deliberate repetition was not run.

Effect: a crash report for unity-settings-daemon; the next session's own daemon runs normally.

## If it is taken up

- (a) Fix candidate, ours: the unit's `Restart=on-failure` respawns the daemon into a session that is being torn down
  after it lost its X server. A restart is only useful while the session's graphical target is still active.
- (b) Outside defect: libatk-bridge (at-spi2-core) calls `dbus_connection_send_with_reply` with a NULL connection from a
  dispatch callback. Not reported upstream.

Reopen if crash reports for unity-settings-daemon appear after X crashes or ordinary logouts.
