# UNITY-20261214-001: session units restart and stall after X loss

status: investigating, re-measured on the current published stack (B, 2026-12-15)

**Report.** From UNITY-20261212-020 (pkg/cb-summary.md), on unity-session +unity5:
- after X loss, unity-panel-service and window-stack-bridge auto-restart and stall in synchronous D-Bus calls to bamf,
  for up to 25 s;
- in the CB pattern, logout took 10-29 s in 2 of 10 boots;
- an autostart unit hit a 5 s stop timeout (indicator-appearance, through unity-session's 50-unity-restart.conf);
- the lockscreen panel (unity-panel-service-lockscreen) keeps the default 90 s stop timeout.

**Boundary set by C.** Before changing unity's lockscreen/, tools/unity-lock-guard*, data/unity7.service.in or the
lock-guard units, ask C, because A has private work there.

## Machine

target2 from Clean-2, with the restore confirmed in the guest. The live stack was installed with setup.sh
(logs/00-setup.txt): unity +unity21, unity-session +unity6, unity-settings-daemon +unity19, ibus
1.5.34~rc2-1ubuntu0.1.

## 1. CB pattern on the current stack (logs/cb, logs/cb-analysis.txt)

The scripts are UNITY-20261212-020's, renamed: cold-first.sh, cycle-a.sh, logout.sh, capture.sh, result.sh and
cb-analyse.sh. Each run:
- starts cold;
- runs `systemctl restart lightdm` as soon as the boot session's compiz exists (X loss under a fresh session);
- sends a measured Logout(1) of the next session once that session is 60 s old.

| boot | result.sh | user jobs empty after Logout | unit restarts after the X loss (bamfdaemon / unity-panel-service) | stop-sigterm timeouts |
|---|---|---|---|---|
| L6CB1 | closed | 2.31 s | 4 / 2 | 0 |
| L6CB2 | closed | 4.55 s | 4 / 0 | 0 |
| L6CB3 | closed | 1.99 s | 4 / 2 | 0 |
| L6CB4 | closed | 5.62 s | 7 / 7 | **1: unity-panel-service, SIGKILL at its 15 s cap at the X loss** |
| L6CB5 | **slow** | **10.53 s**: window-stack-bridge took 10.21 s to stop | 5 / 2 | 0 |
| L6CB6 | closed | 1.65 s | 0 / 0 | 0 |
| L6CB7 | closed | 2.05 s | 0 / 0 | 0 |
| L6CB8 | closed | 1.64 s | 2 / 2 | **1: unity-panel-service, SIGKILL at its 15 s cap at the X loss** |
| L6CB9 | closed | 2.47 s | 3 / 2 | 0 |
| L6CB10 | closed | 1.90 s | 3 / 2 | 0 |

On +unity5 this was 7 closed, 2 slow (10.2 s and 29.1 s) and 1 held by the ibus leftover. Now it is 9 closed and 1
slow. Two things are unchanged:
- In 2 boots the panel blocks at the X loss and is killed at the 15 s cap from UNITY-20261212-020, so its stop no longer
  reaches 25 s.
- window-stack-bridge stalls in the next session.

**What happens at the X loss** (all 10 boots, within 40 s of unity7's exit):
- Every X client of the session exits with **status 1**. That covers unity7, bamfdaemon, unity-panel-service,
  unity-settings-daemon, indicator-keyboard, and the autostart apps (indicator-appearance, nemo, onboard, a11y
  indicator, nm-applet, notify-osd, polkit agent, …).
- The units with `Restart=on-failure` are started again at once, against the display that is gone: "cannot open
  display: :0" and "Authorization required". They fail again until systemd's start limit stops them or the session's
  stop catches them:
  - bamfdaemon (bamfdaemon package);
  - unity-panel-service (unity-services);
  - unity-settings-daemon;
  - indicator-keyboard;
  - the 4 autostart units that carry unity-session's 50-unity-restart.conf (`Restart=on-failure`, `RestartSec=1s`).
- **window-stack-bridge** (hud package) and the panel make synchronous D-Bus calls to `org.ayatana.bamf` while bamf is
  being restarted or activated. They get "NoReply" after 25 s.
  - In L6CB5 the next session's window-stack-bridge, started 86.8 s after boot, was still waiting for bamf at 137 s and
    at 162 s.
  - At the logout its stop waited for that call, 10.2 s.
- unity7 itself is not restarted: UNITY-20261212-020 gave it `RestartPreventExitStatus=1`.

**Next.**
- Trace the bamf → wsb/panel chain in the next session: why bamf is unavailable there (start limit, a stale
  activation, or a restart racing the new X).
- Reproduce the lockscreen panel's 90 s stop.
- Then options for the DC: `RestartPreventExitStatus=1` for the session's X clients, as unity7 has; a display check
  before restart; or graphical-session lifecycle changes. The units come from several packages: ours (unity-session,
  unity), and bamf, hud and indicator-keyboard.
