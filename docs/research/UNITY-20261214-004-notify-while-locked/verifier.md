# UNITY-20261214-004: independent verification

## Pass 1 (2026-12-19, source 6b76c9b, deb sha256 80841e91…)

**Verdict: INCOMPLETE. Review status: REVIEWED.** The bug was not reproduced before and after the fix in a session by
the Verifier, so the status is not INDEPENDENTLY_REPRODUCED.

**Patch identity.** debian/patches/0002 at 6b76c9b, applied on top of 0001, is byte-identical to the patch-queue tree
(830b793). In the build manifest, source_commit is 6b76c9b and the source tree hash matches. The log and deb sha256
match their files, and the deb hash matches the installed one (logs/41).

**Design conformance.**
- held.c is GLib-only, with injected clock and close sender, and the designed caps.
- The hold point is in the Notify handler before any bubble exists. The lock state is read once, and the allocator
  skips both the live and the held ids.
- The three patch-review fixes are present.
- One deviation: design §8 says expiry runs at each hold and at unlock, but `held_expire` runs only from
  `stack_release_held`. The cap bounds memory, and expiry still runs before any release.
- `on_active_changed` has no debug output, so the notify-osd log cannot show which signal was acted on.

**Counterexamples.**
- None for the invariant that every id is either shown or closed: every `held_add` path returns the id or closes it,
  and every D-Bus reply is sent exactly once.
- The lost close at forced quit is pre-existing and minor: an idle-priority deferred close can lose to the
  priority-0 quit timeout. Stock sent no close at all on that path.
- The invariant of one bubble after unlock is broken only by a missed `ActiveChanged(true)` during a re-lock with a
  summary queued behind a critical bubble.

**Mutations (src/held.c, test-held 13/13 on the unmutated tree).** Every mutation was killed except one:
`held_discard_all` sending no close, or reason 3, survives. Mutations of stack.c were reasoned, not built. The
mutation "hold only the queue head" was caught by no case.

**Build.** `override_dh_auto_test` runs test-held under a nocheck guard, and a failure fails the build. The sbuild log
shows PASS: test-held. ru .mo is shipped.

**Missing proof listed:**
1. Another do-not-disturb reason active at unlock with held entries, and a unit assertion on the closes from
   `held_discard_all`.
2. Which locker's signal is acted on.
3. A Unity-lock screenshot of the second summary in the re-lock case.
4. Non-urgent bubbles queued behind a visible one at lock.
5. Expiry at hold, or a recorded design deviation.

## Answers on target (2026-12-19, same deb, `fix/nt2.sh`)

| item | Unity's lock (logs/54, 55) | light-locker (logs/56, 61; cold boot) |
|---|---|---|
| 1, fullscreen at unlock with 2 held | both ids reason 1 at unlock, no summary (black fullscreen shot) | the same |
| 2, ActiveChanged(false) from a non-owner connection while locked | nothing released; the held single appears only after the real unlock (shots/54 spoof-locked, spoof-after-unlock) | the same; dbus-monitor shows the owner (light-locker) and the spoofing connection |
| 3, re-lock, second summary on screen | shots/54 relock-05 and relock-09: "3 … C, B, A" after crit2 closes | shots/56 relock-05 |
| 4a, three sent, lock at once | all 3 held, summary "3 … C, B, A" (all three were queued at layout) | q1 shown and timed out behind the lock; q2 and q3 held, summary "2 … C, B" |
| 4b, v1 on screen, v2 and v3 queued, lock | logs/55: v1 times out behind the lock; summary "2 … C, B" (shots/55) | logs/61: v1 still on screen at unlock and kept; v2 and v3 reason 1, and "2 … C, B" shown after v1 (shots/61) |

Item 1 by unit assertion and item 5 are code changes: they are left to the coordinator's decision on a rebuild.

**Harness notes, not findings:**
- logs/56 queued-visible started with the session still locked. On the first lock after boot the greeter took about
  12 s to start, and light-locker re-locked after the unlock.
- logs/57 and logs/59 also re-locked: light-locker blanks after about 10 s locked and locks again right after an unlock. The case
  now locks for 6 s.
- logs/60 ran with the previous run's summary still on screen.
- logs/58 started locked.

These runs are kept but not counted.

Two crash reports on this boot are unrelated to notify-osd:
- `indicator-session-service` SIGABRT at poweroff (already in the backlog);
- `light-locker` SIGABRT at session start, journal "session_id is not set". It happened on the Clean-2 boot
  before the install, in the stock 1.8.0-3ubuntu4: the crash is dated 18:16:14 local, and dpkg.log has the upgrade
  to +unity6 at 18:17:18. The executable timestamp in the report is March 2026.

## Pass 2 (2026-12-19, source 8bea43c, deb sha256 1730547d…)

**Verdict: PASS. Finding: PATCH_CORRECT. Review status: REVIEWED.** The Verifier had no target VM. The verdict rests on
code review, the Verifier's own unit and mutation runs, and the target logs and screenshots, which it read and viewed.

**Identity.**
- The series at 8bea43c, applied to the orig tarball (3148c4bf…), is byte-identical to the patch-queue tree 1572499
  outside debian/.
- Manifest: source_commit 8bea43c, tree 82a7720.
- The log, deb, ddeb, dsc and debian.tar.xz match the manifest hashes.
- The binary in the deb (e5226667…) matches the one installed in logs/62, and `dpkg -V` is clean.
- The sbuild log shows test-held PASS, with nocheck not set.

**The five missing proofs from pass 1:**
1. Another do-not-disturb reason at unlock: supplied, by the unit test `discard-all-closes-reason-1` and by fullscreen
   at unlock on both lockers (logs/63, 64, shots).
2. Which signal is acted on: sufficient, answered by behaviour.
   - A spoofed `ActiveChanged(false)` from a non-owner releases nothing (logs/54, 56).
   - The same notify-osd process followed the name owner from light-locker to compiz between logs/63 and 64, and its
     releases still worked.
   - The debug log asked for in the DC round-2 conditions was not produced. This replaces it; recorded as a deviation
     in README §5.
3. Unity re-lock summary on screen: supplied (shots/64 relock-05, relock-09).
4. Bubbles queued behind a visible one: supplied on both lockers. This also kills the "hold only the head" mutation.
5. Expiry at each hold: in the code (`stack_hold_bubble`, and `stack_notify_held` after the reply).

**Amendment.** Correct, in agreement with dc-patch-round3. test-held passes 16/16 under fatal-warnings. 21 mutations of
held.c were tried and all were killed, including the two discard mutations that survived pass 1, the age refresh on
replace and on append, the cap, the expiry and the summary.

**Run 5 on target.** Consistent with README §5. In queued-behind the «2 … C, B» summary is not on screen, because the
shot was taken while q1 was still visible. For that case only the closes show it; queued-visible does show it.

**Remaining gaps (accepted, recorded):**
- The placement of the two `held_expire` calls is shown by review only; nothing on target reaches 4 h.
- The cap, `notify-send --wait`, append clients and suspend while held are unit-only or not run on target.
- A missed `ActiveChanged(true)` during a re-lock with a summary queued is still not proven harmless.
- The Verifier did not reproduce the bug before and after the fix itself.

## Pass 3 (2026-12-19, dev chroot, independent before/after)

**Verdict: PASS. Finding: PATCH_CORRECT. Review status: INDEPENDENTLY_REPRODUCED.**

**Sources.** The Verifier built both versions itself, from the source packages:
- stock: the archive's `notify-osd_0.9.35+20.04.20191129-3.dsc`;
- patched: our `build-unity1-c/notify-osd_0.9.35+20.04.20191129-3+unity1.dsc`.

The orig tarball and each debian.tar.xz match their .dsc checksums. Each tree was unpacked with `dpkg-source -x` (stock
applies 0001; patched applies 0001 and 0002) and built with autogen, configure and `make -C src`.

**Harness.** The Verifier wrote its own scripts (verifier-pass3/run.sh, probe.sh and xshot.c). Each case gets a fresh
`dbus-run-session`, Xvfb, the test stand-in `ss-stub` for org.gnome.ScreenSaver, and `nclient`. dbus-monitor records
every case. Bubble windows are found with xwininfo (their map state) and from a root-window screenshot.

| case | stock | patched |
|---|---|---|
| c1: 1 ordinary while locked | never shown (0 viewable windows locked, +1 s and +4 s after unlock; black screenshot); no NotificationClosed ever | not shown while locked; shown as itself at unlock; reason 1 at its timeout |
| c2: 3 from 2 apps while locked | none shown; ids 1–3 never closed | none while locked; 31 ms after unlock ids 1–3 get reason 1 and one summary is shown: "3 notifications while the screen was locked / Chat (2), Mail" |
| c3: critical while locked | shown at once | the same |
| c4: ordinary, unlocked | shown, reason 1 at its timeout | the same |

Screenshots are in verifier-pass3/shots/grid.png (top row stock, bottom row patched). Both builds kept the bus name
and stayed alive.

**Limits.**
- ss-stub stands in for the real lockers. The real lock path (light-locker and Unity's own lock) is the implementer's
  target evidence in logs/50–64: cited, not reproduced by the Verifier.
- Not exercised in this pass: replace, close of a held id, re-lock, fullscreen, the synchronous path, and starting
  while locked. These are covered by smoke-03/04 and the target logs.
- The Verifier did not compare its patched binary with the one in the run-5 deb.

Logs (copied from the Verifier's directory): verifier-pass3/ (build-*.out, dsc-checksums.txt, binaries.sha256,
run-*.out, out-*/ D-Bus traces and daemon logs, shots/).
