# unity-indicator-appearance aborts when the session starts on another display (UNITY-20261213-001)

Owner: agent B (target2). Assigned by C on 2026-12-20, from the UNITY-20261212-012 live check.

```yaml
task: UNITY-20261213-001
title: unity-indicator-appearance aborts (SIGABRT) in its autostart unit during a quick relogin
package: unity-indicator-appearance 1.2build1 (archive); the environment comes from unity-session
target_series: resolute
status: ALREADY_FIXED (FIXED_LOCAL by unity-session 49.4+unity10, UNITY-20261215-007; checked on the live +unity12)
```

## 1. The report

- On target-desktop on 2026-12-13 at 17:18:55Z, with the published stack of that day, unity-indicator-appearance
  1.2build1 aborted (SIGABRT) when its autostart unit started without X authorization.
- The trigger was a quick relogin: Logout, then a lightdm restart within 3 s (`r012.sh` of UNITY-20261212-012).
- The unit has a restart drop-in (`50-unity-restart.conf`), so an abort turns into a restart loop.

## 2. Runs (2026-12-20, target2)

target2 from Clean-2 with the live archive stack (logs/01). Checks with `fix/appcheck.sh`, which reports:
- the unit's state and restart count;
- DISPLAY in the user manager and in the processes, against the seat0 session;
- abort lines in the journal;
- crash files in /var/crash.

The quick relogin is `fix/r012.sh`, the same as in UNITY-20261212-012, run as a system unit:
- Logout(1) of the seat0 session;
- a wait until the session is gone;
- `systemctl restart lightdm` after D seconds;
- the next autologin.

The user manager survived every relogin (the same pid throughout).

The second-display case keeps the user manager alive with an ssh session:
- lock the session on :0 (the greeter starts on :1);
- end the session on :0 with `loginctl terminate-session`;
- log in at the greeter on :1.

| unity-session | path | runs | unity-indicator-appearance |
|---|---|---|---|
| 49.4+unity12 (live; includes +unity10) | quick relogin, D = 1, 2, 3, 1, 2 (logs/03) | 5 | 5 of 5 clean: active, NRestarts 0, no abort lines, no crash file; the manager and the session on :0 |
| 49.4+unity12 | second display (logs/04) | 1 | clean: the manager's DISPLAY follows to :1; appearance runs on :1, NRestarts 0 |
| 49.4+unity9 (control, before +unity10; logs/05) | quick relogin, D = 1, 2, 3, 1, 2 (logs/06) | 5 | 5 of 5 clean: every session was on :0, so a kept DISPLAY=:0 was also correct |
| 49.4+unity9 | second display (logs/07) | 1 | **reproduced** (details below) |

**The +unity9 second-display run in detail.**
- The manager kept DISPLAY=:0 from the ended session, while the new session ran on :1.
- unity-indicator-appearance started with DISPLAY=:0, which has no X server for this session. It logged
  "Can't create a GtkStyleContext without a display connection" and aborted.
- The journal shows `code=dumped, status=6/ABRT` 46 times in about 2.5 minutes, with "restart counter is at 41" at
  the time of the check.
- /var/crash/_usr_bin_unity-indicator-appearance.1000.crash was written.

A note on the check: in that run the summary counter of `appcheck.sh` printed 0. The aborts are in the direct journal
lines and the count printed after it (46).

## 3. Cause and fix

- The abort needs the user manager to outlive a session and the next session to start on another X display.
  - The manager then still holds the earlier session's DISPLAY.
  - An autostart unit started from the manager connects to a display it is not authorized for, or one with no X
    server.
  - unity-indicator-appearance, a Python GTK 3 indicator, then aborts at its first GTK call.
- The quick relogin of the report produces such a session when lightdm's restart moves the new session to another
  display. On target2 every quick relogin came back on :0, so that path alone did not reproduce. The second-display
  case reproduces the same mechanism directly.
- unity-session 49.4+unity10 (UNITY-20261215-007, published 2026-12-20 00:36:45Z) re-imports the Xsession
  environment into the user manager at session start (run-systemd-session). With it the manager's DISPLAY is the
  session's, and the unit starts on the right display (+unity12 rows above).

## 4. Outcome

**ALREADY_FIXED, FIXED_LOCAL: unity-session 49.4+unity10.**
- Reproduced on +unity9 in the second-display case: an abort loop with a crash file.
- Gone on the live +unity12, which contains +unity10's re-import, in the same case and in 5 quick relogins.
- unity-indicator-appearance itself is unchanged (1.2build1). It still aborts if it is started on a display it cannot
  open, but the session no longer starts it on one.

target2 was restored to Clean-2 and confirmed in the guest afterwards (logs/08).
