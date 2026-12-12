# UNITY-20261017-001: test plan for the mixed package states (2026-12-10)

Short names: csm = cinnamon-session 6.4.2-1, usd = unity-settings-daemon, us = unity-session 49.4, ll = light-locker.
Expected results below come from the design and the code; none is measured yet except S0.

## Rules for every state

- target-desktop, known state, guest clock checked, versions recorded with dpkg-query.
- Install, then a cold cycle (power off, wait for safe_to_snapshot=true, start), wait 3 min, session unlocked.
- No debug drop-in: `systemctl --user cat unity-session.service` must show none in a pass/fail run.
- Record per state: versions, kernel, inventory.py output, failed user units, usd and ll PIDs with parent and cgroup,
  GetClients, NRestarts of the app units, journal of csm.
- Compare with S0 by launcher and unit state, not by PID.

What inventory.py cannot see without --debug: its csm column is then "-" or "not-for", and a second copy that exits at
once leaves no process. So a double launch is proven or excluded only by a separate run with csm --debug through a
runtime drop-in. That run is labelled "observation", is never the pass/fail run of the same state, and the drop-in is
removed before the next state. It is done for S0 (2026-12-02 records exist, with csm +unity9), S3 and S4.

## States

| State | csm | usd | us | Expected |
|---|---|---|---|---|
| S0 | +unity9 | +unity17 | +unity2 | baseline, recorded 2026-12-10 |
| S1 | live version when run | **+unity18** | +unity2 | as S0: this is what users get after the first publication |
| S2 | **+unity11** | +unity17 | +unity2 | as S0: no key in unity.session |
| S3 | **+unity11** | **+unity18** | +unity2 | as S0: what users get after the second publication |
| S4 | **+unity11** | **+unity18** | **+unity3** | one launcher, list below |
| S5 | +unity10 | +unity18 | **+unity3**, forced | csm ignores the key: launches as S0, restart drop-ins active |
| S6 | **+unity11** | +unity17 | **+unity3**, forced | second usd expected; shows what the Depends prevents |

S0 has csm +unity9. When B's +unity10 is live, record S0 again with it before the next state (before S1 if it is published before the usd
gate, otherwise before S2), so that B's change and mine do not mix.
S5 and S6 use dpkg --force-depends, are for information only (not pass/fail) and come last; restore the VM afterwards.

### S1, all must hold
- inventory, failed user units and GetClients as in S0
- one usd process, the main PID of unity-settings-daemon.service, NRestarts=0

### S4, all must hold
- observation run: csm starts only at-spi-dbus-bus, light-locker-unity, spice-vdagent, user-dirs-update-gtk,
  xdg-user-dirs (orca only if its condition is true); no entry started by both launchers
- one usd, in unity-settings-daemon.service; no "required" or "failed to register" warning from csm, session not failed
- one light-locker, child of csm; lock and unlock once
- no print-applet process
- zeitgeist-datahub unit active (failed in S0)
- pulseaudio.desktop unit: failed in S0; record it, no expectation (systemd launches it before and after)
- GetClients: same client list as S0
- each of the twelve entries launched twice in S0 is started once, by its systemd unit

### Restart drop-ins (in S4)
For a11y-profile-manager-indicator-autostart, nemo-unity-autostart, onboard-autostart, unity-indicator-appearance:
- `systemctl --user cat` shows 50-unity-restart.conf
- SIGKILL to the unit's main PID: new PID, NRestarts=1
- clean exit (stop through the application's own exit, or status 0): not restarted. An app without a clean exit path is
  reported as not tested
- crash loop, one unit only: SIGKILL repeatedly until the start limit; unit ends failed, session goes on
- login: NRestarts=0 for all four

### Package relations (apt -s, nothing installed)
- us +unity3 with csm +unity10 or usd +unity17 as the only candidates: refused
- us +unity3 with ll +unity5: apt upgrades ll or refuses, never both installed
- downgrade us to +unity2 from S4, cold cycle: inventory as S0

### ll absent (from S4)
Remove ll, cold cycle: csm starts no locker, no error dialog, Unity's own lock works. Reinstall afterwards.

### Session end (in S4)
Log out, restart and shut down from the Unity dialog, each once, and log out once with an inhibitor active; compare with
S0 on the same csm base. After logout and a new login without a reboot: inventory as S4, no second copies left over.

### Upgrade in a running session (S3 to S4 with apt, before the cold cycle)
No app is started or stopped by the upgrade itself; PIDs of usd, ll and the four units unchanged.

## Per publication

1. usd +unity18: S1 before the gate, the same after publication with the served package (downgrade, upgrade, cold cycle).
   Also: the sbuild log shows all checks of test-idle-monitor-dbus passed.
2. csm +unity11: S2 and S3 before its gate, S3 with served packages.
3. us +unity3: the rest before its gate, S4 with served packages.

The us gate needs the S4 restart and session-end checks on the exact gated debs.

Order (C, 2026-12-10): usd +unity18, csm +unity11 after B's +unity10 is live, us +unity3. The task stays open across all
three; pause after the last one.
