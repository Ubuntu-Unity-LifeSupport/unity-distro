# Design Challenger, UNITY-20261214-001, round 1 (2026-12-15)

**Who.** An ephemeral subagent following `.claude/agents/design-challenger.md`. It was read-only.

**What it read:**
- the card (README, DESIGN, logs/cb journals and captures, cb-analysis);
- UNITY-20261212-020's card;
- the sources of unity-session, unity and unity-settings-daemon (`origin/unity/resolute`);
- bamf (launchpad), unity's panel-service and indicator-keyboard (`lib/main.vala`).

**VERDICT: REVISE.** The root cause holds for X loss. R1 is the right core fix. Corrections and scope changes are
required before any code.

## Findings

1. **Root cause: confirmed, with corrections.**
   - **L6CB5.** bamf's 5th restart *succeeded* (83.15 s, against the next X server), which is the same attach
     mechanism as the panel.
     - The start limit itself clears at about 91.8 s.
     - The session stays without BAMF because dbus-daemon's pending activation from 86.93 s never completes
       (dbus#458), and the session bus `service_start_timeout` is 120 s. Every later caller times out at 25 s.
   - **L6CB4 and L6CB8: confirmed.** The panel instance got past `gtk_init`, then failed on the old session's D-Bus
     names, and was SIGKILLed at 15 s. The next session's graphical-session.target came up about 1.8 s after the
     kill, so the next desktop was delayed.
   - **The restart column was wrong for two boots.**
     - L6CB2: the 4 bamf restarts come *after* the measured Logout.
     - L6CB4: 5 of the 7 panel restarts come after the Logout. There the stop of graphical-session.target was refused
       as "destructive" (xdg-desktop-portal had a start job queued), and the units then died from X loss.
     - So the restart loops also happen at a normal logout.
   - **window-stack-bridge** never exits 1 in the 10 journals. It is a victim of the missing bamf, not part of the
     restart loop.
2. **Per-unit status-1 audit (sources).** For each program, status 1 means only an X or `gtk_init` failure (plus
   option-parse errors). Losing the bus name exits 0 or SIGTERM.
   - bamfdaemon, unity-panel-service, unity-settings-daemon and indicator-keyboard: OK.
   - The panel's `ExecStartPre` check exits 1, but that is not the main process status.
   - Autostart units: an accepted, documented risk. Another exit 1, such as a Python traceback, is no longer restarted.
   - window-stack-bridge: drop it from R1. Its source could not be audited, and there is no exit 1.
3. **R5 is replaced** by widening run-systemd-session's `reset-failed` loop to every `PartOf=graphical-session.target`
   unit, whatever its state. reset-failed also resets the start-limit counter. bamf was *inactive* in L6CB5, so the
   current `--state=failed` loop skipped it.
   **R6 is deferred** to a separate task, which also covers the refused graphical-session.target stop at logout.
4. **Layer.** unity-session is right: one package, the unity7 precedent. But drop-ins in `/usr/lib/systemd/user/` apply
   to every session of that user manager, not only Unity sessions; correct that claim. Name the files
   `50-unity-session-*.conf`. indicator-keyboard is ours (`packages/indicator-keyboard`, +unity3); correct the table.
5. **Lockscreen panel.** Not measured, `PartOf=unity-screen-locked.target`, inside C's boundary. Leave it out and send
   C a written proposal (`TimeoutStopSec=15s`, `RestartPreventExitStatus=1`).
6. **Acceptance tests:**
   1. CB ×10 with the X-loss and logout windows counted separately: 0 auto-restarts of the covered units, 0
      start-limit-hit, `org.ayatana.bamf` owned within 10 s of the next graphical-session.target, no stop-sigterm
      timeout, no stop above 5 s.
   2. Normal logout ×10 with 0 auto-restarts.
   3. Quick re-login ×5, with bamf up every time.
   4. SEGV of each covered daemon and of one autostart unit restarts it.
   5. X loss under a session at least 60 s old ×5.
   6. A property check of every covered unit.
   7. If reset-failed is widened: a burst of 6 starts of a dummy unit, then a session start, and the unit starts.

## Owner's actions

README and DESIGN are corrected as listed, and the lockscreen proposal was sent to C. A short round 2 follows.
