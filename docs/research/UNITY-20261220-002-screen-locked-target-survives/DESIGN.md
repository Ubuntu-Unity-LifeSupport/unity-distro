# UNITY-20261220-002 design, revision 1

## Problem

`$XDG_RUNTIME_DIR/unity/locked.stamp` says "Unity's lockscreen was locked" but not *which session* was locked (README
§3). A session ended while locked leaves it behind. The runtime directory lives as long as the user's systemd manager,
so the next session's Unity finds it and prompts a lock at startup (unityshell.cpp:4308).

## Invariants to keep

1. A Unity that restarts (crash, `compiz --replace`, unity7.service restart) while its session is locked locks again.
   This is LP #1308572, the reason for the stamp.
2. Under an automatic login, a user who locked and then rebooted is locked again at the next automatic login. This is
   LP #1600389; the stamp is in the cache directory there.
3. A Unity that starts in a session that was never locked by Unity does not prompt a lock. This is the one broken now.
4. Everything else is unchanged: light-locker as the locker, the lock guard (unity-lock-guard@N), the forwarding code,
   and the unity-screen-locked.target handling.

## Change (option A): the stamp names its session

In `plugins/unityshell/src/unityshell.cpp` (one patch in the unity quilt series):

- **Session id.** `LockStampSession()` returns the logind session id Unity follows: `XDG_SESSION_ID` if set (it is not
  set for unity7.service), else the `Id` of the user's `Display` session from login1. These are the same rules as
  `StartLockGuard` and `unity-lock-guard --kill-retained`. It is a bounded synchronous call (system bus, at most 1 s),
  made once and cached.
  - Not `GetSessionByPID(getpid())`: compiz runs in unity7.service, a user service. logind cannot map such a process
    to a session, so that call fails; only the session leader maps (docs/DECISIONS.md, the light-locker
    XDG_SESSION_PATH entry: "`GetSessionByPID` fails for a process in a user service").
  - `User.Display` is what Unity's own session manager follows (GnomeSessionManager), so the stamp names the session
    Unity actually locks.
- **Writing.** `SaveLockStamp(true)` writes that id as the file's content. Today it writes an empty file.
- **Startup check** (line 4308), instead of "the file exists":
  - automatic login (`session_->AutomaticLogin()`): unchanged, prompt if the stamp exists (invariant 2);
  - stamp content empty, i.e. written by an older Unity: prompt, as today. This fails closed, and such a stamp is gone
    after the next unlock or clean exit;
  - the session id cannot be determined (the login1 call fails or times out): prompt (fail closed);
  - the content equals the current session id: prompt (invariant 1);
  - otherwise the stamp belongs to an ended session: remove it and do not prompt (invariant 3). Log it at INFO.
- **Unreadable stamp** (exists, cannot be read): prompt, as today. No path ever fails open: any doubt means a prompt.
- **Removal** paths (unlock, destructor) are unchanged.

Not changed: the stamp's location, the autologin destructor rule, the lockscreen controller, the forwarding code, the
guard, unity-session.

## Why not (B), removing the runtime stamp in run-systemd-session at session start

- It encodes Unity's private file path in the session package.
- It would also remove a stamp in the one case where a removal is wrong: a session whose run-systemd-session runs
  again while Unity's lock is still valid. Example: unity-session.target restarted inside a locked session; not
  measured.
- It does not help with the stale stamp from a forwarded lock inside one session (README §3). (A) does not fully help
  there either (same session id), so that remains a known limit for both; see below.

## Known limit (both options)

A stamp written by Unity in a session whose lock was later forwarded to light-locker and unlocked there stays until
Unity's own next unlock or clean exit. Unity's `OnScreenUnlocked` does not run on light-locker's unlock. A Unity
restart later *in that same session* would then prompt a lock that is not needed. It fails closed. It is out of scope
here and can be recorded as a backlog item if the DC agrees.

## Version

unity +unity25, on top of A's +unity24 (UNITY-20261220-004) once that is published. It is prepared on +unity23 and
rebased if +unity24 is not out yet. A peer notice goes to A before any build.

## Test plan (target2, live stack plus the test build)

1. The R sequence (README §2): Unity's own lock, the session ended while locked, the manager kept, the next login.
   Expect: not locked; the stale stamp removed; one INFO line.
2. A Unity restart while Unity's own lock is up, in the same session, three ways (as in the earlier lock work):
   compiz killed with SIGSEGV, compiz killed with SIGKILL, and `systemctl --user restart unity7.service`. Expect each
   time: Unity comes back locked (invariant 1), the stamp still names the session, and the lock guard behaves as today.
3. Automatic login (Clean-2 default): Unity's own lock, then a reboot. Expect: locked at the next automatic login
   (invariant 2).
4. A normal lock and unlock with light-locker, and with Unity's own lockscreen. Expect: unchanged; no stamp left after
   Unity's unlock.
5. An old-format (empty) stamp placed by hand before a login. Expect: a prompt (fail closed), then the stamp is
   rewritten with the session id on that lock.
6. Build: the unity package's own test suite. The stamp check is in the unityshell plugin, which has no unit test
   fixture for InitUnityComponents. The target matrix is the regression test, and the test counts of the existing
   suite are recorded.
