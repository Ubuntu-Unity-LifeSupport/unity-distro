# cinnamon-session: end-session requests in an inactive session (UNITY-20261017-003, with UNITY-20261129-001)

Owner: agent B (target2). From UNITY-20260927-014's known limitation (+unity8 Verifier notes, UNITY-20261013-009
README). C bundled UNITY-20261129-001 (option E of UNITY-20261017-002) into the same design and +unity9 build.

```yaml
task: UNITY-20261017-003
title: cinnamon-session - inactive-session end-session cases left after +unity8 (reboot/shutdown without logout_mode,
  a late is_ok=FALSE, an app inhibitor)
package: cinnamon-session 6.4.2-1+unity8 (live)
target_series: resolute
status: reproduced (2026-11-29); existing fix NOT_FIXED upstream; design rounds 1 and 2 REVISE (dc-round1.md,
  dc-round2.md); finding 3 re-measured (logs/20); round 3 REVISE (dc-round3.md);
  split by C 2026-12-01: part 1 (EA + forced end, +unity9) under UNITY-20261129-001, this task keeps part 2, planned as +unity12 (C 2026-12-02: +unity10 = UNITY-20261201-007, +unity11 = UNITY-20261017-001; part 2 rebases on +unity11).
  The Unity pending_action_ reset is UNITY-20261201-006, the return notification UNITY-20261201-004
  2026-12-12: design round 4 for part 2 on the live +unity11 (DESIGN.md), to the Design Challenger.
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

### Lock-screen power menu (logs/22-24, 2026-12-01): out of scope, UNITY-20261201-008

Setup: live stack (indicator-session 17.3.20+21.10.20210613.1-0ubuntu5+unity1, u-s-d +unity17), Unity locked
(`loginctl lock-session`), an app logout inhibitor held, and indicator-session's `power-off` action activated as the
menu item does (`org.gtk.Actions.Activate`).

- What appeared: Unity's end-session dialog **above the lock screen**, titled "Выйти из системы", with no action buttons.
- Enter did nothing; Escape closed it.
- No logind PowerOff/Reboot was called; the session stayed locked; the inhibitor stayed.
- The path is indicator-session → Unity's dialog → logind (`src/backend-dbus/actions.c`:629-640, 829-858). It never
  touches cinnamon-session, so 2B does not change it.
- The button-less dialog over the lock screen is UNITY-20261201-008 (backlog).
- Part 2's T11 guards that 2B leaves this path alone.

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

### Round-2 measurements (2026-12-01, logs/11-18)

Setup:
- target2: the days-old "saved" state was discarded with a restore of Clean-2, then a cold boot. Live archive, InRelease
  2026-12-01 11:44:42 UTC.
- Versions: cinnamon-session 6.4.2-1+unity8, light-locker 1.8.0-3ubuntu4+unity5, unity-settings-daemon
  15.04.1+21.10.20220802-0ubuntu7+unity16, unity 7.7.1+26.04.20260306-0ubuntu3+unity14, lightdm 1.32.0-6ubuntu4+unity2,
  systemd 259.9-0ubuntu0.1, polkitd 127-2ubuntu1.1 (logs/12, 16).
- Temporary throwaway passwords were set on the test VM. None was typed: the unlock was `loginctl unlock-session` and
  the second user was a tty autologin. Restored to Clean-2 afterwards and confirmed inside (logs/15, 18).

Policy read on target2 (`pkaction --verbose`), implicit authorizations:

| action | any | inactive | active |
|---|---|---|---|
| `org.freedesktop.login1.power-off`, `reboot`, and their `-multiple-sessions` variants | auth_admin_keep | auth_admin_keep | yes |
| `org.freedesktop.login1.power-off-ignore-inhibit` | auth_admin_keep | auth_admin_keep | auth_admin_keep |

No rules.d file or .pkla grants login1 power-off or reboot.

Results:
- **M3 (logs/13).** cinnamon-session runs in `user@1000.service/app.slice/unity-session.service`, not in the logind
  session scope. Session teardown therefore does not send it SIGTERM; logind's SessionRemoved is its only notice.
- **M1 (logs/13, 17).** pkcheck on login1 power-off/reboot:

  | subject | session state | result |
  |---|---|---|
  | cinnamon-session (mike, sudo group) | mike's session inactive, greeter or another user's session in front | authorized (rc 0); CanPowerOff/CanReboot "yes" |
  | utest, not admin, its tty session | inactive | challenge (rc 2) |
  | mike, remote ssh session | — | challenge (rc 2) |

  **Corrected by logs/20** (DC round 2, finding 3): that "yes" came from mike's own ssh session. A seatless ssh
  session is active, which made the user `active` for polkit. With no other session, a root timer and the ssh
  session closed:
  - switched away: user State `online`, pkcheck challenge (rc 2);
  - in front: rc 0.
  In real use, a switched-away reboot or shutdown is not authorized for anyone without asking.
- **M2 (logs/14).** In that boot light-locker was not running. On `loginctl activate` the session became Active=yes
  and stayed so, with Unity's own lock screen (LockedHint=yes) until `loginctl unlock-session`.

### Separate finding: which locker runs is a race (logs/16, 17, 03)

- light-locker's autostart file has `NotShowIn=GNOME;Unity;` (also in our +unity5), and systemd's
  `app-light-locker@autostart.service` fails its condition in the Unity session.
- Yet a light-locker process is started about 118 s after boot.
- On 2026-12-01 it exited at once: "the screensaver is already running in this session". compiz owned
  `org.gnome.ScreenSaver` and u-s-d owned `org.freedesktop.ScreenSaver`.
- On 2026-11-29 (same packages) light-locker was running and locked on return (its "Сессия заблокирована" screen,
  logs/03).
- Not investigated further here: who starts it, and which one is intended for Unity. Filed by C as
  UNITY-20261201-003 (agent A, the screensaver-proxy area). The +unity9 design holds for both lockers and does not wait
  for it.

## Files

- `b003.sh` (setup, shutdown, reboot, refuse, inhibit; MODE away|fg); `b003r2.sh` (round-2 measurements, not run yet)
- `xsmp-refuse.c`, `dbus-refuse.py`, `inhibit-hold.py`
- `upstream-sweep.md`
- `dc-round1.md`, `dc-round2.md`, `dc-round3.md`
- `b003r3.sh` (finding-3 re-measurement, root timer)
- logs/01-21
