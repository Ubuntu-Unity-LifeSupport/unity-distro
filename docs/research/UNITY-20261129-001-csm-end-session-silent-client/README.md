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
status: PUBLISHED - cinnamon-session 6.4.2-1+unity9 published 2026-12-01 22:45Z (snapshot
  unity-resolute-20261129-001); live check on target2 PASS 2026-12-02 (gate/target-verification.txt)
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

## 6.4.2-1+unity9 (package branch b/UNITY-20261129-001, 131b643)

Two patches on the published +unity8 (b526443), one commit each in the patch queue, plus the changelog:
- `Don-t-wait-in-END_SESSION-for-clients-already-silent.patch` (patch A, EA);
- `End-the-session-as-a-logout-when-it-is-ended-from-outside.patch` (patch B, the forced end with the latch).

They implement DESIGN.md with conditions C1-C5. A third package commit (131b643) changed the session-source log line
from g_message to g_warning, because the session manager's log handler keeps WARNING and above by default
(`mdm-log.c`:40) and C asked for it on by default.

**Build** (`build-unity9/`):
- sbuild on chroot resolute-amd64-20261129T135236Z: successful, lintian pass;
- the compiler warnings in the changed files are the existing ones (`g_type_class_add_private` ×2, `fscanf`);
- the orig tarball was generated from the package repository's pristine-tar branch: sha256 identical to the published
  6.4.2 orig;
- debs: cinnamon-session sha256 3cae4fed…, cinnamon-session-common c5b65e7f….

**target2** (Clean-2 → live, InRelease 2026-12-01 17:44:36 UTC, then `dpkg -i` of the build, `dpkg -V` clean; u-s-d
+unity17, unity +unity14, compiz +unity3):
- logs/01-06 ran on the first build (f37833e), which differs from the final build only in that log level
  (logs/README-build-a.txt);
- P6 was repeated on the final build;
- every test from logs/07 on ran on the final build;
- every test ran in its own cold boot.

| test | log | result |
|---|---|---|
| P1 switched-away Logout(1) | 02 | ends **31.4 s** after Logout(1), right after the grace (+unity8: about 62 s) |
| P2 xsmp-slow answering after the grace (35 s) | 03 | as accepted: not waited for, Die at 38 s, the session ends in 31.1 s |
| R1 xsmp-slow answering inside the grace (3 s) | 16 | interaction granted and its save completed; the session ends in 31.7 s |
| P4 SIGTERM to main in RUNNING, `disable-log-out=true` | 04 | MainPID = session manager; "being ended from outside"; gone in **0.5 s** |
| P5 SIGTERM 10 s into the grace (app inhibitor, switched away) | 05 | gone in **0.4 s**, no END_SESSION wait for compiz |
| P13 SIGTERM in RUNNING while switched away (X stays) | 09 | gone in **1.4 s**: compiz dropped at the 1 s query timeout (C1), not after 30 s |
| P6 `terminate-session` in the grace | 06, 08 (final build) | "taken from User.Display" at start, then "was removed" and "being ended from outside" at once (165.18 s), before X went away; gone in 0.9 s; the guest stays up |
| P7 the latch: SIGTERM with the end-session dialog up, then the dialog interface's IgnoreInhibitors, Cancel, Restart | 10 | the session manager stays alive in END_SESSION (`IsSessionRunning` false) through all three calls; no assert, no "Cancelling", no "Requesting system"; it ends after the slow-saving client finishes (25 s); the guest stays up |
| P8 SIGTERM, then an XSMP `InteractDone(cancel=True)` | 11 | no return to RUNNING (no "Cancelling"); ends after the slow client |
| P9 SIGTERM, then `terminate-session` | 12 | one terminate action (logged under both journal identifiers); the later SessionRemoved is a no-op |
| P10 SIGTERM during a foreground logout's END_SESSION | 13 | the slow client's save completes (23 s) before Die: the phase timeout is kept |
| P3 return after the grace, before the drop, with an app inhibitor | 15 | the session ended within about 1 s of the return with **no click**: Unity's repeated-Open auto-confirm (UNITY-20261201-007, existing). Whether END_SESSION waited for compiz cannot be told apart; that part rests on code reading |
| regression: non-forced inactive request unchanged | 14 | the first P3 attempt returned too late, so it records the unchanged +unity8 drop with two stale dialogs, as UNITY-20261017-003 logs/06 |
| R2 foreground logout | 17 | 0.3 s |
| R3 foreground logout with at-spi2-registryd stopped | 18 | unchanged: Unity's dialog, the session waits; after SIGCONT it ends in 0.3 s |
| R4 -009/-010 | 19, 20 (unstripped copy of the final build, `.text` identical) | `on_client_disconnected` and `_disconnect_client` once per client; the watch returns 0 after SIGKILL; no GLib critical |
| P11 confirmed reboot waiting on polkit, then terminate | — | **untested** (C3): the precondition (a polkit prompt on screen with the request pending) was not set up |
| P12 a Cinnamon (non-Unity) session | — | **untested**: no Cinnamon session on target2 without new packages |

target2 was restored to Clean-2 afterwards and checked from inside (logs/21).

## After the Verifier (verifier-131b643.md: PASS)

Two of its notes were fixed before the gate (package 2e3bd31; a DC quick check APPROVE, dc-round6-delta.md):
- note 1: a terminate before RUNNING now sets `logout_type = LOGOUT` before EXIT and `csm_quit`, so a later `end_phase`
  in EXIT cannot reach `g_assert_not_reached`;
- note 7: the changelog wording is narrowed to "the session manager no longer asks logind to reboot or power off".

`on_name_lost` (main.c:92-94) has the same latent pattern. By the DC's recommendation it is left to its own backlog
item, UNITY-20261201-011.

The other notes, recorded as facts:
- **P9:** only the order SIGTERM → terminate-session was run; the reverse is untested.
- **P7/P8 "no Cancelling":** that message is `g_debug`, which is not logged by default. The evidence is that the manager
  stayed alive with `IsSessionRunning` false.
- **P6 "before X went away":** inferred from the order of the other events; no X-exit line was recorded.
- **R4:** the `.text` of the unstripped copy equals the final deb's binary (b66a992d…, checked by the Verifier).
- **Timing labels:** "gone in N s" includes about 0.1-0.2 s before the command; P3's return was 37.3 s after
  Logout(1), not 35 s.
- **Regression:** the "unchanged" check covers one inactive case (Logout(1) with an app inhibitor).

Known gaps for the gate: UNITY-20261201-011, UNITY-20261201-007 (P3), UNITY-20261201-006, and part 2
(UNITY-20261017-003).

## The final build (package 2e3bd31): the tested set again, and P3 on +unity8

**Build** (`build-unity9/`, replacing 131b643's):
- sbuild on chroot 20261129T135236Z: successful, lintian pass;
- only the three existing compiler warnings in changed files;
- debs: cinnamon-session sha256 777e0a7e…, cinnamon-session-common 4f9e1690… (logs/30).

The target was Clean-2 → live, at the time light-locker +unity6, u-s-d +unity17, unity +unity14. Each test ran in its
own cold boot.

| test | log | result on 2e3bd31 |
|---|---|---|
| P1 | 31 | 31.4 s |
| P2 | 32 | 32.0 s; the late client gets Die |
| P4 (lockdown) | 33 | 0.5 s |
| P5 | 34 | 0.4 s |
| P6 | 35 | 1.0 s; "taken from User.Display", then "was removed" and "being ended from outside"; the guest stays up |
| P7 (latch, dialog methods) | 36 | alive in END_SESSION through IgnoreInhibitors, Cancel, Restart; ends after the slow client |
| P8 (latch, InteractDone(cancel)) | 37 | no return to RUNNING; ends after the slow client |
| P13 | 38 | 1.1 s |
| R2 foreground logout | 39 | 0.4 s |
| R3 foreground logout, at-spi stopped | 40 (invalid: Logout(1) at t+13 s, before Unity's dialog was registered, so the Gtk fallback ran), 41 | 41: waits with the dialog, ends 0.4 s after SIGCONT |

Not repeated on 2e3bd31:
- P9, P10, P3, R1 and R4 ran on 131b643.
- The only code difference between 131b643 and 2e3bd31 is `logout_type = LOGOUT` in terminate's before-RUNNING branch,
  which none of those tests reaches.

**P3 on the published +unity8** (logs/23; the same steps, cinnamon-session 6.4.2-1+unity8, light-locker +unity6):
- the grace ended at 166.9 s, the return was at about 170.5-172.5 s, and unity-session.service stopped at 173.3 s, with
  no key sent;
- that is the same as +unity9 (logs/15);
- the no-click logout on return is therefore pre-existing, UNITY-20261201-007, and not reachable only through +unity9.

target2 was restored to Clean-2 afterwards and checked from inside (logs/42).

## Stopping point (2026-12-01 ~22:55Z, paused by May)

Done:
- gate 47b17ac, sha256 73a7cbc1855d…;
- C's approve-publication;
- `publish_aptly.py --gate`: live is unity-resolute-20261129-001, with cinnamon-session 6.4.2-1+unity9;
- served-file check passed (gate/target-verification.txt);
- the package default branch `unity/resolute` fast-forwarded to 2e3bd31 (pushed).

Not done:
- **The live VM check**: Clean-2 → live → full-upgrade on target2, then a switched-away logout. Because of it, the
  board still shows **READY_TO_PUBLISH**: taskctl's PUBLISHED needs `target_verified=true`, which is not set without
  that check. The publication itself is live.
- PATCHES.md rows `local` → `published`.
- The merge request to C.
- The worktree cleanup: /srv/build/B-1017-003 (logs and old builds) and the scratchpad.

On resume:
1. The live VM check on target2 (the upgrade started before the pause was left to finish and power the guest off).
2. PUBLISHED with target_verified.
3. PATCHES → published.
4. The merge request.
5. Then UNITY-20261201-007 together with -006.

## Resumed 2026-12-02: the live check, PUBLISHED

- The live VM check passed (gate/target-verification.txt): apt took 6.4.2-1+unity9 from the live repository with the
  gated sha256s, both from Clean-2 and after a downgrade to +unity8. A switched-away logout took 31.4 s and a
  foreground logout 0.4 s.
- The board says PUBLISHED.
- The package default branch `unity/resolute` is at 2e3bd31.
- The PATCHES.md rows are `published`.
