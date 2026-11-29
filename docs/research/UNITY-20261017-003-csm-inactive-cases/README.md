# cinnamon-session: end-session requests in an inactive session (UNITY-20261017-003, with UNITY-20261129-001)

Owner: agent B (target2). From UNITY-20260927-014's known limitation (+unity8 Verifier notes, UNITY-20261013-009
README). C bundled UNITY-20261129-001 (option E of UNITY-20261017-002) into the same design and +unity9 build.

```yaml
task: UNITY-20261017-003
title: cinnamon-session - inactive-session end-session cases left after +unity8 (reboot/shutdown without logout_mode,
  a late is_ok=FALSE, an app inhibitor)
package: cinnamon-session 6.4.2-1+unity8 (live)
target_series: resolute
status: reproduced (2026-11-29); existing fix NOT_FIXED upstream; design round 1 to the DC (DESIGN.md)
architectural_task: true
```

## Setup (logs/01)

- target2: Clean-2 → live (InRelease 2026-11-29 12:47:43 UTC), cinnamon-session 6.4.2-1+unity8, compiz-core
  1:0.9.14.2+25.10.20250930-0ubuntu3+unity3, libsm6 2:1.2.6-1build1.
- The installed binary was replaced by an unstripped copy of the same build: eu-unstrip with its dbgsym, `.text`
  identical, sha256 51516ce6… for the original 0ce16796…. That lets bpftrace probe `end_phase`,
  `_on_query_end_session_timeout`, `end_session_or_report_inhibitors`, `cancel_end_session`,
  `xsmp_query_end_session` and `csm_systemd_attempt_restart/stop` (no `-p`, `-B line`).
- Every run is a cold boot. `b003.sh` switches the session away with `dm-tool switch-to-greeter` (logind
  `Active=no`), sends the request on the user's bus, watches for 120 s, then activates the session again with
  `loginctl activate` and looks at it.
- The test clients only use public APIs in their normal order:
  - `xsmp-refuse.c` (libSM);
  - `dbus-refuse.py` (RegisterClient and `EndSessionResponse`);
  - `inhibit-hold.py` (`Inhibit`, flag 1).
- For the reboot run, a root-held `systemd-inhibit --what=shutdown --mode=block` kept the guest from rebooting.
- target2 was restored to Clean-2 afterwards and checked from inside (logs/09).

## Measured

| log | request (session switched away) | what happens | after return |
|---|---|---|---|
| 02 | `RequestReboot` | +1 s: "Client4 failed to reply" (compiz). No grace, because `logout_mode` is NORMAL. The request goes to the dialog. +26 s: "Failed to open the shell's end-session dialog … Timeout was reached", then CRITICAL "Session not in running phase", `cancel_end_session`, and the Gtk dialog is spawned. `IsSessionRunning` true; `csm_systemd_attempt_restart` never called | two stale dialogs: Unity's "Выключить" with restart and power-off buttons, and the Gtk "Перезапустить" dialog behind it (02-…png) |
| 03 | `RequestShutdown` | the same as 02, at the same times; the guest stays up | the Gtk dialog window is mapped. The lock screen came up when the session was activated (03-…png) |
| 04 | XSMP client answers `SaveYourselfDone(False)` 15 s late | treated as an ordinary answer (`csm-xsmp-client.c`:1253 reports is_ok=TRUE). compiz is dropped after the grace, END_SESSION takes 30 s, and the session ends after 70 s | — |
| 05 | D-Bus client answers `EndSessionResponse(false)` 15 s late | the grace runs (30 s), then the dialog path. +25 s: the same timeout, CRITICAL and cancel. The client gets `CancelEndSession` | the Gtk dialog is mapped |
| 06 | an app's `Inhibit(flags 1)` held | the same as 05. The inhibitor stays registered | the Gtk dialog is mapped |
| 07 | XSMP client `InteractRequest` 3 s late, interaction granted and held | the same as 05. The client gets `ShutdownCancelled` | the Gtk dialog is mapped |
| 08 | foreground control: an app inhibitor, Logout(1) | Unity's dialog "Выйти из системы … открыты файлы" appears at once (08-…png). The session waits in QUERY_END_SESSION (`IsSessionRunning` false) for the user | — |

**The result, for C's question.** None of these cases hangs. In each, the request is **cancelled without anyone being told**:
- about 26 s after the dialog is asked for, which is +1 s for no-prompt reboot/shutdown and after the 30 s grace for the others;
- by `launch_gtk_dialog`'s "previous dialog may have exited" recovery (`csm-manager.c`:4063), because Unity's dialog cannot be opened while compiz is suspended (UNITY-20261017-002).

A stale confirmation dialog is left for a request that no longer exists. A no-prompt reboot or shutdown from a background session never happens.

## Existing fix

NOT_FIXED in linuxmint/cinnamon-session master and 6.8.0, and in gnome-session main. Neither reads the session's
active state in its end-session logic. Trackers: UNKNOWN, no matching report found. Details in upstream-sweep.md.

## Design

DESIGN.md, round 1: the grace for every non-forced request (1A); a protected request held until the session is active
and then asked about (2A); END_SESSION does not wait for clients the grace already dropped (EA, UNITY-20261129-001).

## Files

- `b003.sh` (setup, shutdown, reboot, refuse, inhibit; MODE away|fg)
- `xsmp-refuse.c`, `dbus-refuse.py`, `inhibit-hold.py`
- `upstream-sweep.md`
- logs/01-09
