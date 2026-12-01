# cinnamon-session: END_SESSION waits for a client already silent in an inactive session (UNITY-20261129-001)

Owner: agent B. Filed by C on 2026-11-29 from option E of UNITY-20261017-002. Designed and built together with
UNITY-20261017-003 (one DESIGN, one +unity9). The shared design is
`../UNITY-20261017-003-csm-inactive-cases/DESIGN.md`, option EA.

```yaml
task: UNITY-20261129-001
title: cinnamon-session - in an inactive session, skip in END_SESSION (or give a short timeout to) a client that
  already failed the query phase
package: cinnamon-session 6.4.2-1+unity8 (live)
target_series: resolute
status: part 1 of the shared design (C's split, 2026-12-01): EA plus the forced end in the query phase,
  cinnamon-session +unity9; DESIGN.md (round 4) to the DC
```

## Facts (from UNITY-20261017-002 and UNITY-20261013-009)

- **Why the client is silent.** While the session is switched away, Xorg's AIGLX has suspended compiz (`IgnoreClient` at VT leave, `glx/glxdri2.c`:806 → `glx/glxext.c`:652). Its main thread waits in an XSync, and its XSMP connection is not read until VT enter (UNITY-20261017-002 README, "The blocked call and its cause").
- **Today's timeline for a switched-away Logout(1) on +unity8** (UNITY-20261013-009 logs/16; again on 2026-11-29 in UNITY-20261017-003 logs/04):
  1. The query phase grace runs for 30 s; compiz does not answer.
  2. The session moves to END_SESSION, which sends compiz its SaveYourself again.
  3. compiz does not answer that either, so END_SESSION waits out its own 30 s phase timeout (`CSM_MANAGER_PHASE_TIMEOUT`, `do_phase_end_session`).
  4. The session ends after about 62 s, against about 1 s in the foreground.
- **The reason for the silence lasts as long as the session is inactive.** compiz recovers about 0.3 s after VT enter (UNITY-20261017-002, "Return to the session"). So a client the grace dropped is not expected to answer in END_SESSION while the session stays inactive.
- **compiz itself is not changed.** UNITY-20261017-002 chose option A (no compiz change). This task is the cinnamon-session side of shortening the wait.

## Proposal (EA in the shared DESIGN.md)

The clients the inactive grace drops are remembered. END_SESSION still sends them their SaveYourself, but does not wait for them. A switched-away Logout(1) would take about 32 s instead of about 62 s.

An ordinary slow client answers in the query phase, so it is not on that list. -014 round 2's `xsmp-slow.c` test must still pass.

## Split (C, 2026-12-01)

**Part 1, this task, +unity9** (DESIGN.md here):
- EA;
- SIGTERM and SessionRemoved → FORCE + LOGOUT in any phase, with a latch;
- the lockdown bypass;
- the `session-removed` signal.

**Part 2, UNITY-20261017-003, +unity10:** 1A, 2B, the strict logind gate, settled presence, the `shell_dialog_open`
rule and requester logging. It builds on part 1. The DC's round 1-3 findings for it are in that card.
