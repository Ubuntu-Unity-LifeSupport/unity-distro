# UNITY-20261220-002: Design Challenger, round 2 (DESIGN.md revision 2)

REVISE

Revision 2 meets round 1's conditions 1, 3, 4 and 6 and most of 5. Two problems remain, and both break coordinator constraints. One comes from round 1's own condition 2: caching `AutomaticLogin()` changes the autologin variant. The other: row 7 can still fail open at the stamp level when the stamp names the wrong session. Both fixes are small, so revision 3 can be a delta.

**Round 1's conditions**

1. **Decision table: met.** Rows 1–8 match, and every doubt prompts. Putting row 1 (autologin) before row 2 (unreadable) is harmless, because both prompt.
2. **Lookup at startup: partly met.** The id is looked up once, before `locked` is connected (unityshell.cpp ~4295) and before the check at 4308. No lock can arrive in between: the sync calls do not run the main loop, and the lockscreen controller is created later. But reusing one startup `AutomaticLogin()` value for the stamp *location* is a change. Today `GetLockStampFile()` asks AccountsService again at each lock, unlock and destructor. `AutomaticLogin()` returns false on any error or after 500 ms (GnomeSessionManager.cpp 756–790). With caching, one slow AccountsService at startup sends the stamp to `$XDG_RUNTIME_DIR` for the whole session, and a lock-then-reboot under autologin would no longer re-lock (LP #1600389). The same happens if autologin is turned on during the session. Round 1 asked for this caching; I withdraw that part.
3. **Logging every branch: met.**
4. **Pure helper with gtest cases: met, and it compiles.** `unityshell-private` is `add_unity_test_xless(... EXTRA_SOURCES ${UNITY_SRC}/UnityshellPrivate.cpp)` (tests/CMakeLists.txt:291), and the header includes only `<string>`. That holds only if the helper takes plain inputs (strings and an enum), with no glib or compiz types.
5. **Target tests: met.** A test with a stamp naming a `closing` session is missing. It is optional: row 7's gtest case covers that branch.
6. **README §6(A): met.**

**New in revision 2**

- **The 1 s budget** must be one deadline. When the id lookup uses it all up, `GetSession` and `State` do not run and the result is row 8 (prompt). The `XDG_SESSION_ID` path costs nothing. The design says "the same budget" but does not say this.
- **Row 7 assumes the stamp named this Unity's session.** Nothing guarantees that:
  - `User.Display` can name a different graphical session of the same user (for example xrdp, or another desktop);
  - `XDG_SESSION_ID` can belong to an ssh shell after `compiz --replace` run from ssh.

  If that wrongly named session then ends (NoSuchSession, or `closing`, which with KillUserProcesses=no can last a long time), a Unity that crashes in a session that really is locked drops the stamp and does not prompt. LockOnTakeover would probably still re-lock it, but the stamp path itself fails open, and the constraint is "never fail open".
- **"closing" counts as gone** only if the stamp named the right session. Unity runs in unity7.service, not in the session scope, and dies with that session's X server, so a closing session's processes are not its Unity. The bullet above closes the case where the stamp named the wrong session.
- **Invariant 1** holds for SIGSEGV and SIGKILL (row 6), when the id is unknown at write time (row 3), and when it is unknown at startup (row 5). For the unity7.service restart, the design records which mechanism re-locks instead of assuming the stamp, as round 1 asked.
- **Version** +unity25 after +unity24: fine.

**Conditions for revision 3**

1. Keep the live `AutomaticLogin()` call inside `GetLockStampFile()` for writing and removing the stamp (lock, unlock, destructor). The startup value may be reused only for the startup decision at 4308.
2. Row 7 also needs the **current** session's `LockedHint` read as exactly "no" within the same deadline. "yes", an error or a timeout means row 8 (prompt). This does not weaken the fix: in R1–R3 the new session's LockedHint was "no" when Unity started. Add a gtest case for it.
3. State one deadline (about 1 s) for the whole lookup chain. If it runs out before row 7's checks, the result is row 8.
4. Row 0 only for `G_FILE_ERROR_NOENT`. Any other read error (EACCES, EISDIR, ENOTDIR and so on) is row 2.
5. Row 7 must match the D-Bus error **name** `org.freedesktop.login1.NoSuchSession`, not the message text. Any other error is row 8.
6. The helper's signature must use only std types and a local enum, so that `test-unityshell-private` keeps building without compiz or glib.

Sources: unityshell.cpp 512–522, 4132–4200, 4290–4310; GnomeSessionManager.cpp 125–155, 756–790; tests/CMakeLists.txt 291; UnityshellPrivate.h; DECISIONS.md 498.
