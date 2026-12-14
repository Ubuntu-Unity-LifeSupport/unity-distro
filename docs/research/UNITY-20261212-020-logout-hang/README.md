# Logout sometimes hangs over 60 s in run-systemd-session's stop of graphical-session-pre.target (UNITY-20261212-020)

```yaml
task: UNITY-20261212-020
from: UNITY-20261212-012 (A, target-desktop, 2026-12-12): 2 of 6 Logout(1) hung
package: unity-session 49.4+unity4 (run-systemd-session); possibly any unit of the graphical session
status: 0/22 on the live stack, 0/10 with only unity-session +unity3, 1/10 on the full 2026-12-12 set (mechanism found); C to decide next step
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

## Reproduction run (2026-12-14 05:57-06:24Z, target2; plan approved by C with a control arm)

**Stack:** the same as logs/01: unity +unity19, unity-session +unity4, cinnamon-session +unity12, lightdm +unity2,
gtk-nocsd +unity7, ibus 1.5.34~rc2. target2 came from Clean-2 plus the live stack, with a cold start and NTP synced.

**Method:**
- Every Logout(1) was sent from a root `systemd-run` unit running `gdbus` as mike with the session's bus address
  (logout.sh). No ssh login of mike was open during a logout.
- `capture.sh` ran during each logout in its own root unit:
  - every 0.5 s for up to 90 s: one `list-jobs` call, one `list-units --state=deactivating,activating` call, and the
    scope's process count from cgroupfs;
  - the per-process facts (wchan, State, cgroup, the stuck job's unit settings) would have been recorded once, had
    the scope still existed after 30 s. It never did;
  - the user journal was extracted afterwards (result.sh).
- The capture was running throughout the test.
- **Arm A** (A's pattern, cycle-a.sh): each session was at least 60 s old. Logout(1), then `systemctl restart
  lightdm` as soon as the session left seat0 (autologin starts the next one).
- **Arm B** (the user's path, logout-b.sh): Logout(1), the greeter appears, the password is typed through the VM
  console (vbox type_text), and the session is at least 60 s old before the next logout.

| arm | logouts | hung (scope > 30 s) | slow (5-30 s) | scope gone after Logout |
|---|---|---|---|---|
| A, sessions started by `systemctl restart lightdm` (A1-A10) | 10 | 0 | 0 | 0.9-4.8 s |
| B, sessions started from the greeter (B1-B10) | 10 | 0 | 0 | 1.6-2.3 s |
| warm-up: the boot session (A0) and the last autologin session (B0) | 2 | 0 | 0 | 2.3 s and 1.6 s |

**Every logout followed the same job sequence:** `graphical-session-pre.target stop waiting` behind running stop jobs
(e.g. `unity-panel-service.service`, the Evolution alarm notifier's autostart unit), and all jobs were gone within
about 3 s. Captures, journals and the summary are in logs/captures/.

**What differs from A's 2026-12-12 runs.** At that time:
- the hanging sessions had been started by unity-session's **+unity3** script, whose stale-SESSION_MANAGER bug
  UNITY-20261212-012 fixed in +unity4;
- the stack also had cinnamon-session +unity11 (now +unity12), unity +unity18 (now +unity19) and gtk-nocsd +unity6
  (now +unity7).

Any of these could have removed the hang, and none was varied here. Not tested: the same patterns on the old
versions. That would be a control showing which change, if any, removed it.

## Staged control (C, 2026-12-14): the old versions

**Scoring corrected:** a logout counts as hung by how long mike's user manager still has jobs after the Logout, not
by how long the session scope lives. Arm A restarts lightdm 3 s after the Logout, which ends a hanging scope while
its user units are still stopping. All earlier runs re-scored this way are unchanged (user jobs empty in 0.9-4.8 s).
capture.sh now also records the facts once a stop job has been running for 40 ticks (about 20 s), including the
processes of that unit's cgroup.

| stage | versions (everything else as live) | logouts | hung | user jobs empty after Logout |
|---|---|---|---|---|
| 1 | unity-session 49.4+unity3 only (apt downgrade, dpkg -V clean, package diff: only unity-session) | 10 | 0 | 1.5-2.2 s |
| 2 | the 2026-12-12 set: unity-session +unity3, cinnamon-session +unity11, unity +unity18, gtk-nocsd +unity6 (cold start, then restart lightdm) | 10 | **1 (OLD1)** | OLD1 117 s; others 1.3-2.3 s |

**OLD1**, the first logout after the cold start (logs/02, the user journal 140-275 s; captures cap-OLD1):
- **t=150 s, Logout.** At 162.8 s, while the session was stopping, compiz (PID 3229, still running) asked D-Bus to
  activate the gvfs volume monitors: StartServiceByName for org.gtk.vfs.UDisks2VolumeMonitor, then Afc, GPhoto2, Goa
  and MTP, one after another.
- **The activations could not start.** Those units are ordered after `graphical-session-pre.target`, whose stop was
  waiting. Their start jobs queued behind the stop (the capture shows `gvfs-*-volume-monitor.service start waiting`
  for the whole time), and each call ended only at its 25 s D-Bus timeout ("Error creating proxy …
  StartServiceByName … timed out").
- **175.8 s:** `unity-panel-service` had not exited on SIGTERM (its children were bwrap and glycin-svg) and was killed
  with SIGKILL at its stop timeout. Then `unity7.service` began stopping.
- **265.9 s:** compiz, still inside those blocking activations, was killed with SIGKILL at unity7's 90 s stop timeout.
  Only then did `graphical-session-pre.target` stop, and the next session's queued jobs ran.
- **The hang is a deadlock between D-Bus activation and systemd's stop ordering.** It lasts as long as the stop
  timeouts of the units that hang in it. The run-systemd-session comment already describes the same class of
  problem for the start path.

**Not established:**
- why compiz requests the volume monitors during the stop, and why only in OLD1;
- which of the four version differences matters.

The rate on the old set is 1 of 10 here. A saw 2 of 6.
