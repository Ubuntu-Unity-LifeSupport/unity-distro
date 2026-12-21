# A session ended while locked by Unity makes the next session start locked (UNITY-20261220-002)

Owner: agent B (target2). Assigned by C on 2026-12-20, from an observation in UNITY-20261212-015.

```yaml
task: UNITY-20261220-002
title: after a session locked by Unity's own lockscreen is ended while locked, the next session of the user starts locked
package: unity 7.7.1+26.04.20260306-0ubuntu3+unity23 (live)
target_series: resolute
status: PUBLISHED 2026-12-20T07:11:12Z (snapshot unity-resolute-20261220-002); live check PASS (gate/target-verification.txt)
```

## 1. The report

- A session locked by Unity's own lockscreen was ended while still locked.
- The user's systemd manager kept `unity-screen-locked.target` active.
- The next session of the same user started locked.
- It fails closed: nothing is exposed, but the user must enter the password twice and sees a lockscreen they did not
  ask for.

Unity's own lockscreen is in use when light-locker is not running, or when Unity's legacy locker is configured (screen
reader or on-screen keyboard on, see UNITY-20261017-005).

## 2. Reproduction (2026-12-20, target2)

target2 from Clean-2 with the live archive stack (logs/01): unity +unity23, unity-session 49.4+unity12,
light-locker +unity6. A cold boot, then for each run (`fix/runx.sh`, state with `fix/lockstate.sh`):
- an ssh session keeps the user manager alive across the session end, as a second session or lingering does;
- light-locker is ended (test-only), so Unity owns org.gnome.ScreenSaver;
- `loginctl lock-session` locks with Unity's lockscreen:
  - IsLocked true, LockedHint yes;
  - unity-screen-locked.target active;
  - unity-lock-guard@N running;
- `loginctl terminate-session` while locked;
- the next login is typed at the greeter.

| run | the end | next session | notes |
|---|---|---|---|
| R1 (logs/03) | terminated while locked | **locked** about 20 s after login (LockedHint yes, the unlock greeter) | after the end: target active, unity7 and the lockscreen panel service failed, the guard unit gone |
| R2 (logs/04) | the same, buses recorded | **locked** | session bus: the new Unity calls `org.gnome.ScreenSaver.Lock` on the new light-locker twice (03:33:44.83 and 44.99 UTC), 0.8 s after it requests its D-Bus names; light-locker then locks through LightDM |
| R3 (logs/05, 07) | the same, uprobes on Unity's lockscreen controller | **locked** | the first entry in the new Unity is `OnLockRequested(prompt=true)` at its start, with no logind Lock and no D-Bus call before it |
| C3 (logs/06) | the same, then `$XDG_RUNTIME_DIR/unity/locked.stamp` removed before the login (test-only) | **not locked** | no `OnLockRequested` in the new Unity |

`unity-screen-locked.target` stays active after the end, as reported. However, run-systemd-session's stop of leftover
units stops it at the next session start, before unity7 starts (R2: target stopped 05:33:24, unity7 started 05:33:35).
It is a leftover, not the cause.

## 3. Cause

`plugins/unityshell/src/unityshell.cpp` (unity +unity23):
- `OnScreenLocked()` writes a lock stamp: `SaveLockStamp(true)`, line 4134.
- `OnScreenUnlocked()` removes it (line 4166), and so does `~UnityScreen()` for sessions that are not automatic logins
  (line 521).
- At startup, `InitUnityComponents` runs `if (g_file_test(GetLockStampFile()...)) session_->PromptLockScreen();`
  (line 4308), so that a Unity restarted under a locked session locks again.
- `GetLockStampFile()` (line 4182) is `$XDG_RUNTIME_DIR/unity/locked.stamp`, or the user's cache directory for an
  automatic login.

When the session ends while locked:
- compiz dies with its X server;
- neither the unlock nor the destructor runs, so the stamp stays;
- `/run/user/UID` lives as long as the user's manager, so the stamp reaches the next session's Unity.

That Unity prompts a lock at startup (R3). Because light-locker owns org.gnome.ScreenSaver there, Unity forwards the
lock to it (`ForwardLockOnOther`, then `CallScreenSaver("Lock")`), which accounts for the two Lock calls of R2.

Side effects:
- A stale stamp also survives a whole later session if that session's lock is forwarded to light-locker and unlocked
  there: Unity's `OnScreenUnlocked` does not run then. Seen in C3: the stamp from R3 was still present in the next,
  unlocked session.
- With an automatic login the stamp is in the cache directory and is not removed by the destructor (line 520), so it
  also survives a reboot. That is intended upstream (section 5).

## 4. What is not involved

- The old session: it was removed 21 s before the new Unity started.
- The wrong display session: User.Display pointed to the new session throughout; compiz has no XDG_SESSION_ID.
- unity-lock-guard: its `--kill-retained` start covers only a session whose LockedHint is not "no".
- light-locker on its own: it locks only because Unity calls Lock.
- The leftover `unity-screen-locked.target`: stopped before the new Unity starts.

## 5. Existing fixes (delegated search, 2026-12-20)

- **Origin.** The stamp came in with unity 7.2.0+14.04.20140416-0ubuntu1 (git-ubuntu e6127528), for LP #1308572: a
  lockscreen crash left the session unlocked, so a restarted Unity must lock again.
  https://bugs.launchpad.net/unity/+bug/1308572
- **Autologin.** unity 7.5.0+17.04.20170109-0ubuntu1 (be319827) moved the stamp to the cache directory under an
  automatic login and kept it on exit, so that the screen stays locked after a reboot (LP #1600389).
  https://bugs.launchpad.net/ubuntu/+source/unity/+bug/1600389
- **No later change.** No later commit touches the stamp. This covers all git-ubuntu branches and
  gitlab.com/ubuntu-unity/unity (HEAD 6f01ccb7, 2026-04-21). The stamp never records which session it belongs to.
- **Other series.** resolute, stonking and tenacious carry the same 7.7.1+26.04.20260306-0ubuntu3. Debian has no unity
  package.
- **Reports.** No Launchpad report matches (searches for "locked.stamp", "starts locked", "locked after login").
- **Gaps.** The original merge-proposal review was not read, and bug comments were not searched.

Result: issue search NOT_FOUND; existing fix NOT_FIXED.

## 6. What a fix must keep, and the options

A fix must keep both intended behaviours:
- a Unity that restarts under a locked session locks again (LP #1308572);
- an automatic-login user stays locked after a reboot (LP #1600389).

It must also leave the normal light-locker path alone.

- **(A) unity: bind the stamp to the session.** Write the logind session id (the user's Display session, which is what
  Unity follows) into the stamp. At startup, prompt only if the stamp names the current session, or under an
  automatic login, which keeps LP #1600389. This is the layer that owns the stamp. A stale stamp left by a
  light-locker-unlocked session is covered *across* sessions (the next session drops it), not within that session.
  After dc-round1.md, a stamp naming another session is dropped only when that session is proved gone; see
  DESIGN.md revision 2.
- **(B) unity-session: remove `$XDG_RUNTIME_DIR/unity/locked.stamp` at session start.** run-systemd-session does this
  before unity7 starts, for non-automatic logins only. It is small and in our session package, but it encodes Unity's
  private file path outside Unity, and it does not cover the stale stamp within one session.
- **(C) both.** Not proposed: (A) alone covers the cases.

Proposal: (A), weighed against (B) by the Design Challenger: rounds 1-3 REVISE, round 4 APPROVE
(dc-round1..4.md, DESIGN.md revision 4 with its implementation conditions).

Residual risk (dc-round4 condition 5): GnomeSessionManager picks the session it writes LockedHint to by its own
lookup, under the same rule (XDG_SESSION_ID, else User.Display). The stamp's id and that session could diverge only
through a startup race in which a second display session of the user appears between the two lookups.

target2 was restored to Clean-2 and confirmed in the guest afterwards (logs/08).

## 7. Implementation (2026-12-20)

unity, branch `b/UNITY-20261220-002` on the published +unity23 a5c6572d. It will be rebased onto +unity24
(UNITY-20261220-004) before the gate. A's peer ACK: no overlap.

- **7f92d677** `UnityshellPrivate.{h,cpp}`:
  - `impl::DecideLockStamp()` implements rows 0-8 of DESIGN.md from plain inputs (std types and local enums only);
  - `impl::IsPlainSessionId()` checks `[A-Za-z0-9]`, 1-64 characters;
  - `impl::SameXDisplay()` compares exactly, after stripping only a trailing `.N` screen suffix on both sides;
  - 11 gtest cases in `tests/test_unityshell_private.cpp`, one or more per row.
- **071c4859** `unityshell.{cpp,h}`. `CheckLockStampAtStartup()` replaces the "file exists → prompt" check:
  - `AutomaticLogin()` is asked once, before the deadline;
  - one 1 s login1 deadline covers the whole chain: XDG_SESSION_ID → GetSession, or GetUser → User.Display, then
    `Display` on the returned object path compared with `g_getenv("DISPLAY")`; the stamped session's GetSession
    (NoSuchSession by D-Bus error name) and `State`; the current session's `LockedHint`;
  - the stamp is read with `g_file_get_contents`, and only NOENT counts as no stamp;
  - one INFO line gives the session lookup and one the decision;
  - `SaveLockStamp(true)` writes the cached id (empty when unknown, with an INFO line);
  - writes and removals keep the live `GetLockStampFile()`.
- **8f38bd05** d/changelog: +unity25.

**Unit tests**, in a dev chroot (`unit/mkchroot.sh`: mmdebstrap resolute plus unity's build-deps, as in
UNITY-20261220-004; `unit/build.sh` builds `test-unityshell-private` and the unityshell plugin):
- `test-unityshell-private`: **16 tests from 2 test suites ran, 16 PASSED**, exit 0 (unit/test-fix.log);
- the unityshell plugin builds, exit 0 (unit/make-plugin-tail.log);
- **mutations**, each applied for one build and reverted (unit/*.diff, unit/test-*.log):

| mutation | what it breaks | result |
|---|---|---|
| m1-display-any | the display check always says "same" | caught: LockStampSameXDisplay fails, exit 1 |
| m2-alive-gone | a live other session counts as gone | caught: LockStampOtherSessionOtherwisePrompts fails, exit 1 |
| m3-no-hint | row 7 without the LockedHint condition | caught: LockStampOtherSessionOtherwisePrompts fails, exit 1 |
| m4-error-gone | a lookup error or unknown counts as gone | caught: LockStampOtherSessionOtherwisePrompts fails, exit 1 |

The package build runs with `-DENABLE_UNIT_TESTS=OFF` (debian/rules), so the package's other test suites are not run
by it. The suite this change touches, `test-unityshell-private`, ran in full in the dev chroot (above), and the
Verifier re-ran it there: 16 of 16 passed.

## 8. Builds and target matrix (2026-12-20, target2)

**Builds.**
- Test build: +unity25 on +unity23 (`build-test-u23/`, 472 s, successful).
- Gate build: +unity25 on the published +unity24 401b99e4, source b/UNITY-20261220-002-u25 49476adf, built from
  `packages/unity` (`build-unity25/`, 462 s, successful; unity deb sha256 0d22a5e6...).
- Both use our nux +unity3 as `--extra-package`, as +unity23 and +unity24 did. The archive's nux-4.0.pc requires
  libpcre, which resolute does not have; the first test build failed on exactly that
  (`build-test-u23-failed-no-nux/`).
- The package build runs with `-DENABLE_UNIT_TESTS=OFF`, as before, so the unit tests are those of section 7.
- Rebase onto +unity24: the five source files of this change are byte-identical to the tested ones; only the
  changelog was stacked.

**Target setup.**
- Clean-2 with the live archive.
- The test debs, or later the gate debs, installed with `dpkg -i` (dpkg -V clean).
- A test-only drop-in `~/.config/systemd/user/unity7.service.d/t-log.conf` sets
  `UNITY_LOG_SEVERITY=unity.shell.compiz=INFO`, so that the startup decision's row is logged.
- The user manager is kept alive by an ssh session; `fix/runx.sh` waits until Unity owns com.canonical.Unity.

| test | build | result |
|---|---|---|
| T1 (logs/12) | test | **invalid**: started before Unity was up (light-locker now starts early from Xsession.d), so it is not counted |
| T1b, R sequence (logs/15) | test | the new session's Unity logs `row 7: removed, it names an ended session` (stamp '3', session '16', Display ':0' = DISPLAY ':0'); **not locked**; the stamp is deleted |
| T2, restart under Unity's lock (logs/16) | test | SIGSEGV and SIGKILL: `row 6: prompt`, back **locked**. `systemctl --user restart unity7`: back **locked**; the clean destructor had removed the stamp (row 0), so LockedHint and the guard re-lock it. Invariant 1 holds |
| T3, automatic login (logs/17) | test | AccountsService reports AutomaticLogin=false on our LightDM setup: it reads lightdm.conf, not 50-autologin.conf, and a test-only /etc/gdm3 configuration made no difference and was removed. So the cache-directory stamp of LP #1600389 is inactive here, with or without this change; row 1 is covered by its gtest case |
| T5, hand-placed stamps (logs/18) | test | empty → row 3, garbage → row 4, the id of a live ssh session → row 8, mode 000 → row 2; each **prompts** and Unity locks |
| T1c, R sequence (logs/20) | **gate** | `row 7`, the next session **not locked**, the stamp deleted |
| T2 SIGSEGV (logs/20) | **gate** | `row 6: prompt`, back **locked** |

A normal lock and unlock with light-locker does not touch the stamp, which only Unity's own lock writes. After
Unity's own unlock the stamp is gone (T2 and T5 "unlocked" lines).

## 9. Verification

`verifier.md` pass 1: **PASS, REVIEWED, PATCH_CORRECT**. Non-blocking notes:
- The comment above `CheckLockStampAtStartup()` relies on the main loop not running yet. A lock taken earlier would
  write an empty stamp, which means row 3 next time: it fails closed.
- `Login1Property` does not check the inner GVariant type; login1's interface fixes it.
- `g_bus_get_sync` is not bounded by the deadline (the system bus is normally already connected).
- Not covered on target: a real automatic login (inactive on our LightDM setup), `compiz --replace`, and a stamp naming
  a `closing` session (its gtest case covers it).
