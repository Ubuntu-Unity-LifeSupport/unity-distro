# Logout sometimes hangs over 60 s in run-systemd-session's stop of graphical-session-pre.target (UNITY-20261212-020)

```yaml
task: UNITY-20261212-020
from: UNITY-20261212-012 (A, target-desktop, 2026-12-12): 2 of 6 Logout(1) hung
package: unity-session 49.4+unity4 (run-systemd-session); possibly any unit of the graphical session
status: read-only investigation and reproduction plan (2026-12-14); no fix before C's word
```

## What A saw (UNITY-20261212-012 card, runs unity3-d3 and u4-d3b-1)

- **Stack:** live, with unity +unity18, unity-session +unity3, cinnamon-session +unity11 and lightdm +unity2.
- **Frequency:** 2 of 6 Logout(1) calls hung. In both, the session had been started by `systemctl restart lightdm`
  right after the previous session ended. The other sessions closed in 1.6-2.1 s.
- **What the scope still held:** lightdm's session child, unity-session, run-systemd-session and its child
  `systemctl --user stop graphical-session-pre.target`, plus the ibus processes.
- **How it ended:** the session stayed online until LightDM was restarted 60 s later.

## The code path (unity-session 49.4+unity4, `run-systemd-session`)

1. At session start the script orders every service that is `PartOf=graphical-session.target` after
   `graphical-session-pre.target`, through drop-ins in `$XDG_RUNTIME_DIR/systemd/user/<unit>.d/`.
2. It then runs `systemctl --user start --wait "$1"`.
3. When that returns, at logout, it runs `systemctl --user stop graphical-session-pre.target` and waits.
4. systemd stops a unit only after everything ordered after it has stopped. So that stop waits for every graphical
   session service to stop, and each of them may take its own stop timeout.

## Read-only facts on the live stack (logs/01, target2, 2026-12-14)

The stack: unity +unity19, unity-session +unity4, cinnamon-session +unity12, lightdm +unity2, gtk-nocsd +unity7,
ibus 1.5.34~rc2-1ubuntu0.1. Run in a fresh session after a cold start.
- **The units the stop waits for:** 24 services ordered after `graphical-session-pre.target`, all with
  `TimeoutStopUSec=1min 30s` and `KillMode=control-group`. They are bamfdaemon, the gvfs monitors, hud, the indicators,
  unity7, unity-session, unity-settings-daemon, window-stack-bridge, zeitgeist and others.
- **The autostart apps** (`app-*@autostart.service`) have 5 s and are not ordered after the pre target.
- **ibus** runs in the session scope, not as a user unit: ibus-daemon, ibus-dconf, ibus-ui-gtk3,
  ibus-extension-gtk3, ibus-x11 and ibus-engine-simple, with gtk-nocsd watchers on the two GTK ones. ibus-portal runs
  in dbus.service. So ibus is not among the units the stop waits for, but it stays in the scope until the scope ends.

## Not known yet

- Which unit's stop job is still running during a hang, and why (a hung ExecStop, a process that ignores SIGTERM, a
  D-Bus call waiting for a gone peer, or a start job of the next session that the stop is queued behind).
- Why only sessions started by `systemctl restart lightdm` right after the previous session ended. One candidate:
  the old session's user units are still deactivating when the new session's script runs its own "stop lingering
  units" step, so jobs of two sessions overlap in one user manager.

## Reproduction plan (passive, ordinary use; target2)

1. target2 from Clean-2 on the live stack above, cold start, session older than 60 s, NTP checked.
2. **Logout without holding the user manager open.** The Logout(1) is sent from a root transient unit
   (`systemd-run` running `gdbus` with the session's bus address) rather than from an ssh login as mike. An ssh login
   creates a second logind session, which keeps the user manager and its units alive. A noted "without ssh" for the
   same reason. ssh is used only before and after, to read logs.
3. **A's pattern:** Logout(1), then `systemctl restart lightdm` as soon as the session scope is gone or after 3 s
   (autologin starts the next session at once), then again after the session is 60 s old. Ten cycles, and more if
   none hangs.
4. **Capture during each logout,** from a root unit that does not join the session, every 0.5 s for 90 s:
   - `systemctl --user -M mike@ list-jobs`;
   - the user units in `deactivating` / `activating` state;
   - the session scope's processes;
   - `loginctl session-status`.
   Plus the user journal with monotonic timestamps from 10 s before the Logout. The output goes to
   /var/log/t020/ and is copied to builder after each cycle.
5. **Classify each logout:** closed (scope gone < 5 s) or hung (scope present after 30 s). For a hang, record which job
   is running and which unit's process is still alive.
6. **No fix, no drop-in and no timeout change** until the cause is shown and C has the plan and the result.
