# UNITY-20261129-003: a compiz restart from another VT no longer ends the Unity session (unity +unity16)

Agent A, target `target-desktop`. From UNITY-20261017-005 (K2). Follow-up: UNITY-20261201-010.
Published 2026-12-02 16:46:55Z (snapshot unity-resolute-20261129-003, `gate/`); default branch
`unity/resolute` fast-forwarded ca2287d6..62adc60a.

## What was wrong

unity7.service (unity) starts compiz after two ExecStartPre steps; the second,
`compiz-profile-selector` (`tools/compiz-profile-selector.in`), runs
`/usr/lib/nux/unity_support_test -p` on every start to choose the 3D or
low-gfx compiz profile. `-p` bypasses nux's own `/tmp/unity_support_test.0`
shortcut (`tools/unity_support_test.c`), so the probe opens the display and
makes a GLX context current each time.

The probe blocks while the X server's VT is not the active one: on VT 7 it
returns in 0.1 s; after `chvt 3` it was still waiting when a 20 s timeout
killed it (`target-dev/run3-probe-vt.txt`).

So when compiz crashes while the user is on another VT - for example while the
session is locked and light-locker's greeter is on VT 8 - systemd's restart
(Restart=on-failure) hangs in ExecStartPre. After TimeoutStartSec (90 s)
start-pre fails, `unity-session.target` (RequiredBy) fails by dependency, the
graphical session is torn down and LightDM closes it: the user is logged out
and loses unsaved work (`target-dev/run1-*`, unity +unity15, SIGSEGV to
compiz).

compiz itself, started while another VT is active, waits early in its start
and continues when VT 7 is active again; being `Type=simple` it counts as
started, so no start timeout applies (`target-dev/run5-compiz-waits-vt3.txt`).
Only the blocking ExecStartPre ends the session.

A second restart path exists: compiz runs with `libgtk-nocsd` preloaded, and
GTK-NoCSD's crash handler re-executes the crashed compiz without the library
in parallel with systemd's restart. In every measured crash it lost: it exited
with "Screen 0 on display ":0" already has a window manager" while the dying
compiz still held the selection, or it was killed with unity7's cgroup
(`target-dev/run7-*`, 10 crashes: 7 and 3). The outcome depends on timing;
not changed here.

Existing fixes: none. unity 7.7.1+26.04.20260306-0ubuntu3 is the newest in
26.04, 26.10 and devel; `ubuntu/devel` of gitlab.com/ubuntu-unity/unity
(6f01ccb739) still runs the probe unconditionally (last change to the selector
in 2017). nux 4.0.8+18.10.20180623-0ubuntu15 (`ubuntu/devel` 2c1878a8da):
unchanged tool. GTK-NoCSD 4.8 and main (5e933b8131): no exception for systemd
units or window managers. No report found (nearest: LP 1659226, 1495027,
2024646).

## What is fixed

`compiz-profile-selector` runs the probe once per X server and reuses the
result on restarts:

- The result is stored in `$XDG_RUNTIME_DIR/unity/compiz-supports-3d` as
  `<boot id> <DISPLAY> <Xorg pid> <Xorg start time> <true|false>`; the X
  server is found from `/tmp/.X<n>-lock` for `$DISPLAY` (unity7's environment
  has DISPLAY, XAUTHORITY and XDG_RUNTIME_DIR, no session id). A stored line is
  reused only if all four match: a new X server (a new login, another display,
  a reboot, a driver change that restarts X) probes again. The runtime
  directory can outlive a login (an open ssh session, linger); the key does
  not (`target-dev/run8-relogin-ssh-open.txt`: new Xorg, probe again).
- Only rc 0 (supported) and rc 1 (not supported) are stored; nux's rc 5
  ("unable to open display", no GLX: "not an error we should cache"), a
  timeout, exec errors and a probe killed by a signal are not.
- The write is `<file>.tmp` + `mv` with errors ignored, so it cannot fail the
  start; a read accepts only an exact key match and `true` or `false`.
- The probe is bounded by `timeout -k 5 30`; without a result the profile is
  low-gfx and nothing is stored.
- A restart while the session is locked and no screen locker is running keeps
  the previous behaviour (follow-up UNITY-20261201-010). If that state cannot
  be determined, the previous behaviour is kept too.
- `UNITY_LOW_GFX_MODE` and the lowgfx gsetting are still read on every start;
  only the probe result is stored. `UNITY_LOW_GFX_MODE=1` also affects the probe
  itself, so the stored value reflects the environment of the first start under
  that X server.

The other ExecStartPre step (`systemd-prestart-check`) and the selector's
helpers (`compiz-config-profile-setter`, `unity-active-plugins-safety-check`)
make no X calls; with the stored value start-pre completes at once on VT 8.

Design reviewed by the Design Challenger in four rounds (APPROVE on round 4).
Verifier: PASS (branch 62adc60a; harness re-run, packaged file and manifest checked).

## Checks

- **Stub harness** (`dev/harness/run.sh SELECTOR`, output `dev/harness/results.txt`): runs a copy of the
  selector with the probe and the session tools replaced by stubs, a fake X
  lock and a private runtime dir. 18 checks: rc 0/1 stored and reused; rc 5,
  SIGSEGV and timeout not stored; garbage, empty, bad value and another X
  server re-probed; read-only directory; no X lock file; locked with no screen
  locker, loginctl failing and no Display session: probe as before, nothing
  reused; locked with a locker owning the name, and unlocked: stored value
  used. The unity +unity15 selector (`dev/harness/compiz-profile-selector.unity15`)
  fails 12 (it hangs, stores nothing or uses no stored value); a prototype without the locked-session
  rule fails the 3 guard cases.
- **Target, prototypes** (`target-dev/`; `run1-*` is unity +unity15 with light-locker's
  greeter on VT 8 - the record's "segv-unlocked" header is the script's run label,
  not the session state; unity +unity15 with the selector
  replaced, light-locker +unity6):
  - crash with light-locker's greeter on VT 8: 10 of 10 sessions survived,
    unity7 active again 5-19 s after the crash (`run7`); with the final rule 3
    of 3 (`run12`); after unlock and VT 7 compiz finishes starting. The first
    crash of a boot is the slowest.
  - crash with a text console active, away 6 min: session survived, compiz
    finished starting on return (`run9`).
  - logout with an ssh session open, new login: new Xorg, probe again (`run8`).
  - shutdown with compiz waiting on an inactive VT: the X server's exit ends
    it, no stop delay (`run10`).
  - a restart while the session is locked and no screen locker is running:
    same outcome as unity +unity15.

- **Target, package** (`build-unity/` debs, sha256 in
  `target-dev/pkg-unity16-checks.txt`; cold boot): the first start stores
  `<boot id> :0 <Xorg pid> <start> true` and uses profile `ubuntu:unity`;
  3 crashes with light-locker's greeter on VT 8: sessions survived, unity7
  active again 8-15 s after the crash, compiz finished starting after unlock
  and VT 7; a restart while the session is locked and no screen locker is
  running: same outcome as unity +unity15.

## Residuals

- A stop of unity7 alone while compiz waits on an inactive VT (X running)
  takes TimeoutStopSec (90 s) and SIGKILL (`run5`); unchanged (UNITY-20261202-002).
- With no stored value (no X lock file, read-only runtime dir) a restart on an
  inactive VT waits for the 30 s timeout, falls back to low-gfx and
  `compiz-config-profile-setter` switches the profile in dconf mid-session.
- GTK-NoCSD's parallel re-exec of compiz depends on timing (never won here);
  tied to the preload decision of 2026-10-12 (UNITY-20261202-001).
- The restart while the session is locked and no screen locker is running:
  UNITY-20261201-010.
