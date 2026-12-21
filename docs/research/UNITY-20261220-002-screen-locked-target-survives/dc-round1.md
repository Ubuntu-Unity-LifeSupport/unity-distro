# UNITY-20261220-002: Design Challenger, round 1 (DESIGN.md revision 1)

REVISE

Option A is the right layer and the right overall approach. Before any code, revision 2 should change one rule, fix one wrong claim about tests, and fix two test expectations.

**Reasons**

1. **The layer is correct.** unityshell owns the stamp: it writes it, removes it, and checks it at startup. Option B would put Unity's private file path into unity-session. B also cannot tell a session that ended from a session script that restarted inside a locked session. The lockscreen controller already re-locks from logind's LockedHint (`LockOnTakeover`, `ForwardLockOnOther`), and that check is tied to one session. The stamp exists for the case LockedHint does not cover, so it stays, as the constraint requires.

2. **The removal rule can fail open.** The design removes the stamp and skips the prompt when the stamp's id differs from the current id. That rule is only safe if `User.Display` names the same session at write time and at check time. In the runs it did (README §4). Nothing guarantees it for multi-seat, a second graphical session of the same user, or a stale `XDG_SESSION_ID` in the manager's environment. If the two ids differ while the stamped session is still alive, a crashed Unity in a locked session comes back unlocked. The fix: remove only when the stamp's session is proved gone. That means `GetSession(stamped_id)` returns NoSuchSession, or the session's `State` is `closing`. In every other mismatch, prompt. It costs one more call on the same bus within the same time budget. Identity errors then only cost an extra prompt, and session-id reuse stops mattering. Ids are not reused within one boot anyway (audit session ids only count up), and the runtime dir is tmpfs.

3. **Sync calls at startup are acceptable.** `GetLockStampFile()` already makes two synchronous AccountsService calls (500 ms each) through `AutomaticLogin()`, at this same line and at every lock and unlock. But the id lookup must happen at startup and be cached. If it runs lazily in `OnScreenLocked`, the lock waits up to 1 s.

4. **Invariant 2 (autologin) is kept**, since the comparison is skipped there.

5. **Invariant 1 is kept** for SIGSEGV and SIGKILL, because the destructor does not run and the stamp stays. For a unity7.service restart, compiz gets SIGTERM, `~UnityScreen` probably runs, and it removes the stamp. In that case the re-lock comes from LockedHint and the guard, not from the stamp. Test 2's expectation "the stamp still names the session" is then wrong for that case. Worse, the SIGKILL test could pass through `LockOnTakeover` even if the stamp code were broken.

6. **The no-fixture claim is wrong.** `plugins/unityshell/src/UnityshellPrivate.{h,cpp}` already has gtest coverage in `tests/test_unityshell_private.cpp`. A small pure helper that makes the stamp decision fits there.

7. **The empty-stamp rule (old format means prompt) is sound.** The known limit (a lock forwarded to light-locker inside one session) fails closed. A backlog item is fine.

8. **The card and the design disagree.** README §6(A) says A covers the stale stamp after a light-locker unlock. It covers it across sessions (the C3 stamp from session 25 would be removed in session 54), not within one session.

**Conditions**

1. Startup decision, outside autologin:
   - empty content: prompt;
   - content not a plain session id (characters `[A-Za-z0-9]`, at most 64): prompt;
   - current id unknown (call failed, timed out, empty id, or path `/`): prompt;
   - content equals the current id: prompt;
   - stamped session gone (NoSuchSession) or `closing`: remove the stamp, no prompt;
   - anything else, including a failed or timed-out `GetSession`: prompt.
2. Look up the current id once in `InitUnityComponents`, bounded to 1 s in total, before connecting `locked`, and cache it. If it is unknown, `SaveLockStamp(true)` writes an empty stamp, which means a prompt next time, and logs why. Call `AutomaticLogin()` once at that point and reuse the result instead of calling it again through `GetLockStampFile()`.
3. Log every branch at INFO: stamp id, current id, decision. The tests then show which path re-locked.
4. Put the decision in a pure helper in UnityshellPrivate, with gtest cases for each branch in condition 1. That is the regression test. Keep the target matrix as well.
5. Target tests to add or fix:
   - a hand-placed stamp naming a **live** other session (the ssh session the runs already keep): prompt;
   - garbage content: prompt;
   - unreadable stamp (`chmod 000`): prompt;
   - SIGKILL and SIGSEGV: the log shows the "same session" branch, with `OnLockRequested(prompt)` before `LockOnTakeover` (as in the R3 trace);
   - unity7.service restart: record whether the stamp survives and which mechanism re-locks; expect "comes back locked", not "stamp still present";
   - `compiz --replace`, if it is included, the same way.
6. Correct README §6(A) on what is covered across sessions versus within one.

**Card and design fields affected**
- README: status line (DC round 1: REVISE) and §6 (A's claim about coverage).
- DESIGN: "Change", startup check and Unreadable bullets (decision table), where the id is looked up and cached, Test plan items 2, 5 and 6, and the test-fixture statement. "Known limit" and "Version" (+unity25) stay as written.

Sources: unityshell.cpp 512–522, 4132–4220 and 4308; GnomeSessionManager.cpp 125–155 and 756–790; LockScreenController.cpp 469–560 and 813–840; unity-lock-guard.c 1242–1300; logs 05–07; DECISIONS.md line 498.
