# Design: no auto-restart of compiz after the X server is gone (UNITY-20261212-020)

C's decision, 2026-12-14: fix at moderate priority. Direction: stop the auto-restart of compiz for a display that is
gone. Hardening is for the DC to weigh. Asynchronous D-Bus in Unity and changes to run-systemd-session's drop-ins
are out of scope. Prefer a place outside the unity source package, because A holds unity +unity20.

## The failure (README, "(a)")

1. X is lost under a live session (here `systemctl restart lightdm`).
2. compiz exits with status 1 (`XIO: fatal IO error 111 … on X server ":0"`).
3. `unity7.service`'s `Restart=on-failure` restarts it at once in the user manager.
4. That compiz blocks in synchronous D-Bus activations, whose start jobs queue behind the old session's stop.
5. The new session's run-systemd-session then stops it as a lingering unit. Blocked, it ignores SIGTERM until the
   90 s stop timeout.

Result: 9 of 10 cold boots hung. In every hung boot unity7 was the only unit that reached a stop timeout
(journal-boot-CB*). In the one that closed, systemd did not auto-restart unity7.

## Where unity7.service comes from

The unity source package: `data/unity7.service.in` → `/usr/lib/systemd/user/unity7.service`.

```
[Service]
ExecStartPre=@UNITY_LIBDIR@/systemd-prestart-check
ExecStartPre=@UNITY_LIBDIR@/compiz-profile-selector
ExecStart=/usr/bin/compiz
Restart=on-failure
```

unity-session already ships drop-ins for other packages' user units: `50-unity-restart.conf` for four autostart
units (UNITY-20261212-005), installed from `debian/rules`. So a drop-in `/usr/lib/systemd/user/unity7.service.d/*.conf`
from unity-session is the established place, outside unity.

## Which signal is reliable (logs/06-07, target2, 2026-12-14; passive sampling every 0.2 s)

| candidate | at the auto-restart (80.93 s) | usable? |
|---|---|---|
| logind: an active graphical seat0 session of the user | the old session 3 was removed at 80.03 s, and the **new session 14 was already active at 80.82 s** | no, the new session exists before the restart |
| `/tmp/.X11-unix/X0` or `$DISPLAY` reachable | the new X server is up, and the restarted compiz even connected to it (running at 81.91 s) | no |
| `XDG_SESSION_ID` in the unit environment | the user manager has none (only DISPLAY, XAUTHORITY, XDG_SESSION_TYPE) | no |
| `unity-session.target` active | an auto-restart of unity7 stops the target in the same transaction, on a real crash too (journal "Stopped target unity-session.target" at the restart) | no |
| **compiz's exit status** | **X loss: `code=exited, status=1`** (every CB boot; XIO line first). A real crash: `code=dumped, status=11/SEGV` (UNITY-20261202-001 logs/04 and 07: kill -SEGV, NRestarts 1) | **yes**: a crash is a signal, X loss is exit 1 |

Exit status 1 also comes from compiz start failures, such as "GTK init failed" or "cannot open display" when X or its
authority is gone. Restarting those right away did not help in any trace: they failed again, or connected and then
blocked (CB2: restart counter 1, "Authorization required").

## Options

**O1, chosen as the minimal fix.** A drop-in from unity-session, `/usr/lib/systemd/user/unity7.service.d/50-unity-session-no-restart-on-x-loss.conf` (the name follows DC point 8):

```
[Service]
RestartPreventExitStatus=1
```

- **X loss and start failures:** with exit 1, compiz is not restarted. unity7 stays failed until the next session's
  run-systemd-session resets the failed graphical-session units and starts `unity-session.target`, which starts
  unity7 normally after `graphical-session-pre.target`. That step is already there.
- **Crashes:** SIGSEGV, SIGABRT and the like are signals, so `Restart=on-failure` still restarts compiz.
- **Risk:** a compiz that exits with status 1 inside a live session is no longer restarted. From the code and the
  traces, compiz exits 1 only on fatal X errors and on start failures, and in both cases the X server or its
  authority is gone. An exit 1 in a live session that a restart would have fixed was not seen. The DC should
  challenge this.

**O2, hardening for the DC to weigh.** In the same drop-in, `TimeoutStopSec=` for unity7, e.g. 15 s instead of 90 s.
- It bounds any stop of compiz that is blocked, not only this trigger.
- A normal compiz stop takes about 1-2 s (arm B: user jobs empty in 1.6-2.3 s), so 15 s leaves a wide margin.
- It does not prevent the deadlock, only shortens it.

**O3, not now (C):** make compiz honor SIGTERM during unityshell init, or make Unity's D-Bus activations
asynchronous. Both are in the unity source package (+unity21), and the second is broad.

**O4, rejected:** an `ExecCondition=` on a session or display check. The table above shows that no such signal
separates this restart from a legitimate one.

## Package and version

unity-session 49.4+unity5:
- the drop-in file;
- an install step in `debian/rules`, the same way `autostart-restart.conf` is installed;
- the changelog.

No change to the unity package.

## Tests (target2, cold cycles only, passive)

1. **The trigger:** the CB pattern of the README ((a), 10 cold boots). Expected 9/10 → 0/10 hung, unity7 shows no
   auto-restart after the X loss, and the new session's desktop comes up promptly.
2. **No regression on the ordinary paths:**
   - arm B (greeter login, Logout(1)), 10 cycles;
   - arm A (logout, then `restart lightdm` once the session has left), 10 cycles;
   - user jobs empty in under 5 s, as before.
3. **Real crashes still restart:** in a live session, `kill -SEGV` to compiz (an ordinary signal, as in
   UNITY-20261202-001 G3). Expected `code=dumped`, NRestarts 1, and compiz running again.
4. **The unit as systemd sees it:** `systemctl --user show unity7 -p RestartPreventExitStatus` (and
   `-p TimeoutStopUSec` if O2 is taken).

## Round 1 result (dc-round1.md): APPROVE WITH CONDITIONS, with the conditions tested on a prototype

- **C1, X loss under a fully started compiz:** 5/5 ended `code=exited, status=1` (logs/09). O1 covers the case
  users hit. No compiz-side handler is needed.
- **C2, the crash/selection race:** SEGV ×10, 3 of them locked. All 10 ended `dumped` and were restarted, with no
  "already has a window manager" and no exit 1 (logs/08). The residual risk stays documented: a crash that loses the
  selection race ends in exit 1 and is not restarted until the next login. It was not seen in 10 crashes, and the
  gtk-nocsd parallel re-exec that caused the 18 losses in UNITY-20261129-003 is gone (inert in compiz since +unity7).
- **O2 taken:** `TimeoutStopSec=15s`. A normal stop under load takes 0.15-0.38 s (logs/10b).
- **Final drop-in:**

```
[Service]
RestartPreventExitStatus=1
TimeoutStopSec=15s
```

- **Package:** unity-session 49.4+unity5, installed from `debian/rules` to
  `usr/lib/systemd/user/unity7.service.d/50-unity-session-no-restart-on-x-loss.conf`.
- **Tests on the built package:**
  - the CB pattern ×10, passing only if no unit reaches stop-sigterm (DC point 6);
  - arm A and arm B ×10 each;
  - SEGV ×10, 3 of them locked;
  - X loss under a session at least 60 s old ×5;
  - the property check.
- **Peer notice:** the exact drop-in text goes to A with the gate's peer notice (C).
