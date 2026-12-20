# UNITY-20261220-002 design, revision 2

Revision 2 follows dc-round1.md (REVISE). Changes from revision 1:
- a stamp naming another session is removed only when that session is proved gone;
- the session id is looked up once, at startup;
- branches are logged;
- the decision is a pure helper with gtest cases;
- the test plan is corrected.

## Problem

`$XDG_RUNTIME_DIR/unity/locked.stamp` says "Unity's lockscreen was locked" but not *which session* was locked (README
§3). A session ended while locked leaves it behind. The runtime directory lives as long as the user's systemd manager,
so the next session's Unity finds it and prompts a lock at startup (unityshell.cpp:4308).

## Invariants to keep

1. A Unity that restarts while its session is locked locks again (LP #1308572). The restart can be a crash, SIGKILL,
   `compiz --replace` or a unity7.service restart.
2. Under an automatic login, a user who locked and rebooted is locked again at the next automatic login (LP #1600389;
   the stamp is in the cache directory). Kept exactly: no comparison under an automatic login.
3. A Unity that starts in a session that was never locked by Unity does not prompt a lock because of a stamp from an
   ended session. This is the one broken now.
4. Everything else is unchanged:
   - light-locker as the locker;
   - the lock guard;
   - the forwarding code (LockOnTakeover / ForwardLockOnOther, which re-lock from logind's LockedHint);
   - unity-screen-locked.target.
5. Any doubt prompts. No branch fails open.

## Change (option A): the stamp names its session; a stamp is dropped only for a session that is gone

**Session id.** It is looked up once, early in `InitUnityComponents` before `locked` is connected, bounded to 1 s in
total, and cached:
- `XDG_SESSION_ID` if set (it is not set for unity7.service);
- otherwise the `Id` of the user's `Display` session from login1. This is the same rule as `StartLockGuard` and
  `unity-lock-guard --kill-retained`, and it is the session Unity's session manager follows.
- Not `GetSessionByPID(getpid())`: compiz runs in a user service, which logind cannot map to a session
  (docs/DECISIONS.md, "`GetSessionByPID` fails for a process in a user service").

An empty id, the path `/`, an error or a timeout means "unknown". `AutomaticLogin()` is called once at the same point,
and the result is reused for the stamp location.

**Writing.** `SaveLockStamp(true)` writes the cached id as the file's content. If the id is unknown it writes an empty
stamp, which means a prompt next time, and logs why.

**Startup decision** (replaces "the file exists → prompt"). In order; the first match decides:

| # | condition | decision |
|---|---|---|
| 0 | no stamp | nothing |
| 1 | automatic login | prompt (unchanged, invariant 2) |
| 2 | the stamp cannot be read | prompt |
| 3 | content empty (an older Unity's stamp, or written without a known id) | prompt |
| 4 | content not a plain session id (`[A-Za-z0-9]`, 1-64 characters) | prompt |
| 5 | current id unknown | prompt |
| 6 | content equals the current id | prompt (invariant 1) |
| 7 | login1 `GetSession(stamped id)` answers NoSuchSession, or the session's `State` is `closing` | remove the stamp, no prompt (invariant 3) |
| 8 | anything else, including a live other session, or a failed or timed-out `GetSession` / `State` | prompt |

- Row 7 uses the same bus and the same 1 s budget as the id lookup.
- logind never reuses a session id within one boot (ids only count up), and the runtime directory is tmpfs, so a stamp
  cannot name a new session by accident across a reboot either.
- Every branch logs one INFO line: the stamp id, the current id, the row, the decision.

**Code layout.**
- The decision (rows 1-8 from their inputs) is a pure function in `plugins/unityshell/src/UnityshellPrivate.{h,cpp}`
  (`impl::LockStampDecision`).
- The D-Bus lookups and the file I/O stay in unityshell.cpp.
- New gtest cases in `tests/test_unityshell_private.cpp` cover every row. These are the regression test, and the
  existing suite's counts are recorded with them.

**Not changed:**
- the stamp's location;
- the autologin destructor rule (line 520);
- the removal on Unity's unlock and in the destructor;
- the lockscreen controller, the forwarding code, the guard, unity-session.

## Why not (B), removing the runtime stamp in run-systemd-session at session start

- It puts Unity's private file path into the session package.
- It cannot tell an ended session from a session script restarted inside a locked session.
- The stamp's owner (unityshell) is the layer that knows the session it locked.

## Known limit

A stamp written in a session whose lock was later forwarded to light-locker and unlocked there stays *within that
session*: Unity's `OnScreenUnlocked` does not run on light-locker's unlock. A Unity restart later in the same session
would prompt a lock that is not needed. This fails closed.

Revision 2 covers that stamp *across* sessions: the next session removes it by row 7, since its session is gone. It
does not cover it within the session. That part is a backlog item.

## Version

unity +unity25, on top of A's +unity24 (UNITY-20261220-004) once that is published. It is prepared on +unity23 and
rebased if needed. A peer notice goes to A before any build.

## Test plan (target2, live stack plus the test build)

Unit: the new gtest cases, one per row, plus the full unity test suite with counts and exit status.

Target:
1. The R sequence (README §2), with the manager kept and the next login. Expect: not locked, row 7 in the log, the
   stamp removed.
2. A Unity restart while Unity's own lock is up, in the same session:
   - SIGSEGV and SIGKILL of compiz: expect it to come back locked, with row 6 in the log and `OnLockRequested(prompt)`
     before `LockOnTakeover` in the uprobe trace (the stamp, not LockedHint, re-locks);
   - `systemctl --user restart unity7.service` (and `compiz --replace` if included): expect it to come back locked.
     Record whether the destructor removed the stamp and which mechanism re-locked.
3. Automatic login (Clean-2 default): Unity's own lock, then a reboot. Expect: locked at the next automatic login
   (row 1).
4. A normal lock and unlock with light-locker, and with Unity's own lockscreen. Expect: unchanged, and no stamp left
   after Unity's unlock.
5. Hand-placed stamps before a login (the ssh session the runs keep is a live other session). Expect a prompt for each:
   - an empty stamp (row 3);
   - garbage content (row 4);
   - the id of the live ssh session (row 8);
   - a stamp with mode 000 (row 2).
