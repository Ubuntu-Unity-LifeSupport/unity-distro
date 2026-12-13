# UNITY-20261212-012: stale SESSION_MANAGER after logout and a quick new login

unity-session 49.4+unity4, on our published +unity3. Found in UNITY-20261212-005 (also on +unity2, so not from that
change).

## Problem

After a logout and a new login without a reboot, the generated `app-pulseaudio@autostart.service` of the new session
can fail: `start-pulseaudio-x11` asks PulseAudio for `module-x11-xsmp` with the address of the previous session's
XSMP socket, which is gone; the module fails and the script exits 1 (`module-x11-publish` and
`module-x11-cork-request` are loaded).

## Cause

- cinnamon-session (6.4.2-1+unity11) exports `SESSION_MANAGER`, the address of its XSMP socket, through
  `csm_util_setenv` (`csm-xsmp-server.c:669`) to its own environment, to the D-Bus activation environment and to the
  systemd user manager (`csm_util_setenv`, `csm-util.c:767`, calls `SetEnvironment` at `csm-util.c:747`). Nothing removes it. Its start-time
  `UnsetAndSetEnvironment` list (`csm-util.c:78`) does not include it.
- unity-session's `run-systemd-session` (Ubuntu's gnome-session packaging script from 2016, 9445e079 in that history; our package history starts at the 2025 import `2febab2`) clears only
  `GNOME_DESKTOP_SESSION_ID` at the end.
- The user manager (`user@1000.service`) outlives the session when the user has another session (ssh, a TTY), when the
  old session is slow to close, or for logind's `UserStopDelaySec` (10 s) after the last session. The next session's
  xdg-autostart units start inside `systemctl --user start --wait unity-session.target`, before the new
  cinnamon-session sets the new value, and inherit the old one.

On a cold boot, and after a new login that comes once the user manager has stopped, there is no value yet when the unit
starts, so `module-x11-xsmp` is not requested at all (UNITY-20261017-001).

## Reproduction (target-desktop, live stack, unity-session +unity3, records in [`runs/`](runs/))

[`r012.sh`](r012.sh) runs as a system unit while no ssh session of the user is open (it waits for that): it asks
cinnamon-session to log out (`org.gnome.SessionManager.Logout 1`), waits for the session to end, waits D seconds,
restarts LightDM for the autologin and records the user manager, `SESSION_MANAGER` and the app unit. (The +unity3 runs
used an earlier version without the "after the session" line.)

| run | case | result |
|---|---|---|
| `unity3-d3b` | session gone 1.6 s after Logout, new login 3 s later | same user manager PID; app unit **failed** (that it used the old address is inferred: the same manager still held it, no xsmp module loaded, and with the address removed first the unit works, `u4-d3b-1`; the address the unit read was not recorded) |
| `unity3-d20` | new login 20 s later | the user manager had stopped; app unit ok |
| `unity3-d3` | the old session still not gone 60 s after Logout, then new login | app unit **failed** |

## Existing fix

None (read-only sweep, 2026-12-12): GNOME's gnome-session never unset `SESSION_MANAGER` and removed XSMP in 49.0
(3f863880); Ubuntu's `run-systemd-session` never touched it; Cinnamon master (6.8.0) is the same as ours (071312e adds
an unset helper used only for input-method variables); MATE has the same leak; KDE Plasma restores the systemd
environment at logout. No report of this failure was found; related: Debian #935194 (Xfce refuses an inherited
`SESSION_MANAGER`).

## Change

Package branch `a/UNITY-20261212-012` (on +unity3 `d908ae1`):
- `fa1e693` `run-systemd-session`: `systemctl --user unset-environment SESSION_MANAGER || true` before
  `systemctl --user start --wait "$1"`, and again after it, next to the existing `GNOME_DESKTOP_SESSION_ID` line.
  `|| true` keeps a failed unset from stopping the login or, under `set -e`, the teardown that follows.
- `b7c1280` changelog 49.4+unity4.

Design Challenger (2026-12-12): **APPROVE**, with the `|| true` as a required change. The unset before the start is
the fix: the failing unit starts inside `start --wait`. The unset after the end is cleanup for anything the lingering
user manager starts later. Alternatives weighed: cinnamon-session's start-time list (it runs while the early units are
already starting), an unset at cinnamon-session's exit (misses crashes), an Xsession.d script (every X session type;
the workaround rejected in Debian #935194).

## Build

`sbuild` PASS in the 20261210T000000Z chroot with `--task-id UNITY-20261212-012` ([`build/`](build/)); lintian
`no-manual-page` for `/usr/bin/unity-session`, as before.

## Tests on target with the built deb

`install-unity4.txt`: the deb (sha256 381f2bcf...) installed over +unity3; both lines in
`/usr/libexec/run-systemd-session`. NTP synchronised.

| run | case | result |
|---|---|---|
| `u4-d3b-1` | the running session was started by the +unity3 script; Logout, new login 3 s later | the old session had not ended after 60 s (it hung in `systemctl --user stop graphical-session-pre.target`); the new session (+unity4 script): same user manager, `SESSION_MANAGER` = the new socket, app unit **ok** |
| `u4-d3b-2` | session started by the +unity4 script; Logout, new login 3 s later | right after the session `SESSION_MANAGER` is unset in the user manager (the unset after the end ran); new login: same user manager, new socket, app unit **ok** |
| `u4-other` | another session of the user kept open (a PAM session of `mike` started with `systemd-run -p PAMName=login`), Logout, new login 3 s later | unset after the end ran; app unit **ok** |
| `u4-coldboot` | reboot | app unit ok, 0 failed user units, `SESSION_MANAGER` = the session's socket |

Afterwards the live +unity3 was reinstalled (sha256 eaf186ba..., equal to the pool file of our repository), the test files removed
(`target-after-cleanup.txt`).

## Known gaps

- Under `set -e`, when `systemctl --user start --wait` returns an error, none of the lines after it run: the existing
  `GNOME_DESKTOP_SESSION_ID` cleanup, the new unset and the stop of `graphical-session-pre.target` (before this change
  too). The unset before the next session's start covers `SESSION_MANAGER`.
- The user's dbus-daemon keeps the old value in its own activation environment until the new cinnamon-session updates
  it; only D-Bus services started directly by dbus-daemon (not through systemd) see it, and for them it is a failed
  XSMP connection, not an error.
- Two graphical sessions of one user in one user manager stay unsupported, as before: `run-systemd-session` stops the
  running session's graphical targets when the next one starts, and the last session to write `SESSION_MANAGER`,
  `DISPLAY` or `XAUTHORITY` wins. One ordering case: if an old session's script still waits in `start --wait` when
  the new session's script stops `graphical-session.target`, the old script goes on to its unset after the end; were
  that later than the new cinnamon-session's export, it would remove the new value (the existing
  `GNOME_DESKTOP_SESSION_ID=` line has the same race). In the runs the old script was always past that point first.
- Seen on the way, not part of this change: a session started by the +unity3 script hung for over 60 s in
  `systemctl --user stop graphical-session-pre.target` after the Logout (`u4-d3b-1`, `unity3-d3`); the cause was not
  traced.

## Publication

Published 2026-12-13T15:15:12Z, snapshot `unity-resolute-20261212-012` on the live `unity-resolute-20261017-003`
(gate in [`gate/`](gate/)). Live check on target from the published stack, after a cold cycle: the served deb equals
the gated build (381f2bcf...); Logout and a new login 3 s later: `SESSION_MANAGER` unset after the session, the new
session has its own socket, `app-pulseaudio@autostart.service` ok (`runs/live-1.txt`, `runs/live-install.txt`,
`gate/target-verification.txt`). PASS.

## Verifier

2026-12-12: **PASS**, REVIEWED. Minor points corrected afterwards: the `SetEnvironment` line number, the old
address stated as an inference, the ordering case in the known gaps, the source of "2016".
