# cinnamon-session: end-session requests in an inactive session (UNITY-20261017-003, with UNITY-20261129-001)

Owner: agent B (target2). From UNITY-20260927-014's known limitation (+unity8 Verifier notes, UNITY-20261013-009
README). C bundled UNITY-20261129-001 (option E of UNITY-20261017-002) into the same design and +unity9 build.

```yaml
task: UNITY-20261017-003
title: cinnamon-session - inactive-session end-session cases left after +unity8 (reboot/shutdown without logout_mode,
  a late is_ok=FALSE, an app inhibitor)
package: cinnamon-session 6.4.2-1+unity8 (live)
target_series: resolute
status: reproduced (2026-11-29); existing fix NOT_FIXED upstream; design round 1 REVISE (dc-round1.md); paused
  2026-11-29 19:00Z before the round-2 measurements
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

**`SaveYourselfDone(False)` (log 04) is not a deviation.**
- gnome-session's XSMP code, as long as it existed, did the same (40.8 `gsm-xsmp-client.c` `save_yourself_done_callback`: `end_session_response (TRUE, …)` with the same comment).
- The XSMP specification (X11R7.7 `xsmp`, section 7, SaveYourselfDone) only says that a client whose save failed "should set it to `False`". It says nothing about what the session manager does with False.
- A client stops a shutdown with InteractDone(cancel-shutdown=True), which cinnamon-session honours (`interact_done_callback`), or holds the logout by keeping an interaction open (log 07).

## Existing fix

NOT_FIXED in linuxmint/cinnamon-session master and 6.8.0, and in gnome-session main. Neither reads the session's
active state in its end-session logic. Trackers: UNKNOWN, no matching report found. Details in upstream-sweep.md.

## Design

DESIGN.md, round 1: the grace for every non-forced request (1A); a protected request held until the session is active
and then asked about (2A); END_SESSION does not wait for clients the grace already dropped (EA, UNITY-20261129-001).

## Design review

Round 1 (dc-round1.md): **REVISE**.

Blocking findings:
1. With 1A, a background RequestShutdown/RequestReboot could log the user out without powering off. logind's
   PowerOff/Reboot from an inactive session needs polkit authorization nobody can give, and `on_shutdown_prepared`
   quits the session anyway (`csm-systemd.c`:473-482).
2. With 2A, light-locker can make the activation brief, and opening the dialog then would hit the compiz suspension
   and `launch_gtk_dialog`'s cancel again.
3. While held, SIGTERM and logind's SessionRemoved are ignored.
4. The hold has to sit only on `end_session_or_report_inhibitors`' open-a-dialog branch.
5. EA has to drop clients that answer or disconnect, apply only while still inactive, and end END_SESSION at once when
   nobody is left to wait for.

Corrections:
- NORMAL reaches the query phase before confirmation on Unity (`show_end_session_dialog`).
- For XSMP, END_SESSION's SaveYourself is only queued behind the unanswered one.

### Before round 2 (to do on resume)

Static policy on target2 (`pkaction --verbose`, 2026-11-29, Clean-2 → live setup that was not completed). Implicit
authorizations, in the order any / inactive / active:

| action | any | inactive | active |
|---|---|---|---|
| `org.freedesktop.login1.power-off` | auth_admin_keep | auth_admin_keep | yes |
| `org.freedesktop.login1.power-off-multiple-sessions` | auth_admin_keep | auth_admin_keep | yes |
| `org.freedesktop.login1.power-off-ignore-inhibit` | auth_admin_keep | auth_admin_keep | auth_admin_keep |
| `org.freedesktop.login1.reboot` | auth_admin_keep | auth_admin_keep | yes |
| `org.freedesktop.login1.reboot-multiple-sessions` | auth_admin_keep | auth_admin_keep | yes |

Rules files in `/usr/share/polkit-1/rules.d/` (49-ubuntu-admin, com.ubuntu.desktop, 01-unity-greeter and others) may
change this. The inactive-session answer is therefore to be measured, not read off the policy.

Measurements still to do (`b003r2.sh`):
1. `CanPowerOff`/`CanReboot` asked from inside mike's switched-away session, with the greeter in front and with a
   second user's session active.
2. mike's `Active` timeline around `loginctl activate` and the light-locker unlock.

Both need temporary passwords on the test machine. They are read from 0600 files outside the repository and typed
through the vbox keyboard, never written down. Round 2 of DESIGN.md follows from the results.

## Files

- `b003.sh` (setup, shutdown, reboot, refuse, inhibit; MODE away|fg); `b003r2.sh` (round-2 measurements, not run yet)
- `xsmp-refuse.c`, `dbus-refuse.py`, `inhibit-hold.py`
- `upstream-sweep.md`
- `dc-round1.md`
- logs/01-10
