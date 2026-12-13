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
  2026-12-12: part 2 design rounds 4-6 (round 6 APPROVE with conditions); cinnamon-session +unity12 built and tested on
  target2 ("Part 2" below); Verifier and gate next.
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

## Part 2: cinnamon-session 6.4.2-1+unity12 (2026-12-12)

Design: DESIGN.md, rounds 4-6. Rounds 4 and 5 were REVISE, round 6 APPROVE with conditions (dc-round4/5/6.md); the
conditions are applied in code. M1 was measured before the gate code was final (DESIGN.md, "M1"; logs/30 INVALID, logs/32).

**Source.** cinnamon-session `b/UNITY-20261017-003` 4cf58c2, on the live +unity11 56c1f79:
- 4cf58c2: after a failed Open, an unreadable presence leads to the cancel only after a timeout or no reply
  (Verifier finding 5).
- b262d1c: three patches:
  - `Track-whether-the-session-is-present-and-settled`;
  - `Decide-an-end-session-query-only-when-the-user-has-settled`;
  - `Cancel-an-end-session-request-nobody-can-answer`.
- 7a90c9f: the changelog.
- 20e74cc: the shell's own cancel is logged at warning level. cinnamon-session's log handler drops message-level lines
  (mdm-log.c); this was found in T7.

Clock note: the header of logs/31 (and logs/30, INVALID) is target2's own clock in the boot after the 15:22Z Clean-2
restore, about 3 minutes behind builder (seen at 16:34Z). M1 (logs/32) and the test runs came after a cold cycle with
the clock checked.

**Build.** `build-unity12/` was made with `scripts/build_sbuild.py --task-id UNITY-20261017-003`. The unit test passed
(1/1). No new compiler warnings. The deb sha256 is 98f10f8a…; cinnamon-session-common is b0a1eae5….

**Target tests.**
- **Setup:** target2 on the live stack: unity +unity18, light-locker +unity6, systemd 259.9-0ubuntu0.1, polkitd
  127-2ubuntu1.1. The gated debs were installed with `dpkg -i` (dpkg -V clean).
- **Instrumentation:**
  - the binary was replaced by its unstripped copy for the uprobes (`.text` identical, checked with objcopy);
  - cinnamon-session ran with `--debug` through a user drop-in.
- **Before each batch:** a cold cycle; the session manager was more than 60 s old; NTP was synchronised.
- **Scripts:** t12.sh, t12b.sh, gated-run.sh, gated-run2.sh.
- **Three builds were tested:**
  - **r2, the gated build 4cf58c2** (deb 98f10f8a…), after the Verifier's finding 5: logs/70-93. **These runs are the
    record.**
  - the first gated build 20e74cc (deb 2449b15f…): logs/50-65, superseded;
  - the development build 7a90c9f: logs/33-49.
  The three differ only in the warning level of one line (20e74cc) and in the Open-failure fallback (4cf58c2).

| claim | record (r2, 4cf58c2) | result |
|---|---|---|
| T1b: Unity's own Shutdown while switched away (light-locker) is cancelled, nothing on return | 72 | Unity runs the method only when its VT is back; csm gets it with the session active and locked and cancels it at once ("the session is locked …", requester compiz); Close sent; nothing on return |
| T1: a switched-away no-dialog RequestReboot is cancelled when logind would ask (a root-held block inhibitor) | 73 | grace 30 s, CanReboot "challenge", then cancelled ("… (challenge). In its way: compiz (not responding)"); the guest stays up |
| T2: the same with nothing in the way goes on (M1: logind "yes") | 93 | grace 30 s, "unattended reboot: yes", END_SESSION at once, then a reboot |
| T8: an application's suspend inhibitor; csm's own logind lock does not change the gate | 92 | the lock is "block-weak"; grace, "unattended reboot: yes", then a reboot (the answer M1 predicts) |
| T3: an application's logout inhibitor, switched away, Logout(0) | 74 | cancelled after the grace; the warning names the inhibitor and compiz (not responding) |
| T4: a refusing D-Bus client, switched away, Logout(1) | 75 | cancelled after the grace; the warning names the client |
| Unity's lock: a request that needs a dialog is cancelled at once | 77 | cancelled right after the request; nothing over the lock screen |
| T5: no Open while the session is not settled when Unity's lock follows an activation | 81 | no deferral line and no Open until the settle after the unlock inside the grace (the order of the lock and compiz's reply is not visible in this log: t12b.sh filters the reply lines); the dialog came 3 s after the unlock. The window where compiz answers before the lock was seen only in dev log 44 (deferred, then cancelled as locked) |
| T6: back and unlocked during the grace, the dialog without waiting for the grace to end | 82 | the dialog opens when the session settles, 3 s after the unlock |
| T7a: a dialog opened in front stays and decides nothing while away (light-locker) | 76 | still there 20 s after the inhibitor ended; 3 s after the return the request is decided again and the shell asked again |
| T7b: a dialog opened in front, then Unity's lock | 83 | Unity cancels its dialog. The "shell cancelled" warning was not written: Unity's Canceled came before logind's LockedHint, so the user still counted as settled. Limitation; the warning was seen only in log 61 (first gated build, INVALID as T6, cancelling T5's leftover request) |
| T10: SIGTERM during the grace ends the session as a logout, the machine stays up (part 1) | 89 | "ending it as a logout", then QUERY_END_SESSION, END_SESSION, EXIT |
| T10: -014's switched-away Logout(1) | 90 | ends 31 s after the request (grace, then EA skips the silent client) |
| T10: Logout(1) in front | 91 | ends at once (16 ms) |
| T10: Unity's own Shutdown in front | dev 38 | Open, ConfirmedShutdown, then the guest powers off (not rerun on 4cf58c2: it is the unchanged settled path) |
| T11: no SaveYourself ping-pong with compiz after cancels | 86 | at most 8 lines a minute across the boot's cancels |
| T12: the power key | 87 (84 FAILED as a test: the session was still locked before the "unlocked" key); control on +unity11: 67 | unlocked: Open, then Unity's Canceled 1.7 ms later, the same as +unity11 (side finding). Under Unity's lock, +unity11 shows Unity's dialog over the lock screen; +unity12 cancels it ("the session is locked", requester unity-settings-daemon) |
| T13: a request inside the settle window after an unlock is deferred until settled, then the dialog | 78, 88 (79 does not test it: the guest stalled about 2 s and the request came after the settle) | by csm's own clock the requests came 0.60 s and 2.40 s after the presence change (scripted 1 s and 2.7 s after the unlock command); "deferring …", then the dialog when the settle timer fires 3.000 s after the presence change; no "Not responding" inhibitor |
| T15: `unity --replace` with the dialog open | 85 | the old compiz leaving re-ran the decision; the second Open got NoReply; the fresh read said present, so the Gtk fallback cancelled; the next request got Unity's dialog. The owner-change escape was not reached on this path |
| T16: a cancel before the session settles does not lose the settle timer | 80 | an XSMP client's InteractDone(cancel) while not settled; the next request gets the dialog at once |
| T9 (last-client exit), T14 (switch during Open), and an unreadable presence re-read after a failed Open (4cf58c2) | — | not run; covered by review only, as the design allows (Verifier round 2) |

Clock note: after the T8 reboot (logs/92) the guest booted about 6.4 minutes behind and was stepped by NTP: the
journal's boot starts at 21:18:02 EET while `uptime -s` later says 21:24:31. No result depends on absolute guest times.

**Verifier**: round 1 (at 20e74cc) FAIL on evidence, no code defect; finding 5 fixed in 4cf58c2 and the suite rerun.
Round 2 (verifier-4cf58c2.md): **PASS, REVIEWED**; its non-blocking notes are applied in this table.

**Behaviour change**, also in the changelog: with Unity's lock screen up, a request that needs a confirmation dialog is
cancelled at once, with a journal warning, instead of opening the end-session dialog over the lock screen (T12
control, logs/67).

**Side finding, not changed by +unity12:** the power key while unlocked. unity-settings-daemon calls csm Shutdown, csm
opens Unity's dialog, and Unity answers Canceled 1-3 ms later while its dialog stays on screen. This is the same on
+unity11 (logs/67) and +unity12 (logs/87, dev 47), for C.

## Files

- `b003.sh` (setup, shutdown, reboot, refuse, inhibit; MODE away|fg); `b003r2.sh` (round-2 measurements, not run yet)
- `xsmp-refuse.c`, `dbus-refuse.py`, `inhibit-hold.py`
- `upstream-sweep.md`
- `dc-round1.md`, `dc-round2.md`, `dc-round3.md`
- `b003r3.sh` (finding-3 re-measurement, root timer)
- logs/01-24 (part 1 and earlier rounds), logs/30-93 (part 2)
- `m1.sh`, `t12.sh`, `t12b.sh`, `gated-run.sh`, `gated-run2.sh` (part 2)
- `dc-round4.md`, `dc-round5.md`, `dc-round6.md`
