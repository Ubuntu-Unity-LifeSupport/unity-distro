# UNITY-20261220-002: Design Challenger, round 3 (DESIGN.md revision 3)

REVISE

Revision 3 meets round 2's conditions 1, 3, 4, 5 and 6 as written. Condition 2 is written as asked, but it does not do what item 2 says it does. It does not close the wrong-session case, because Unity writes its own LockedHint to the same wrong session.

**Conditions 1–6**
1. **Met.** `GetLockStampFile()` still asks AccountsService live for lock, unlock and the destructor (unityshell.cpp 520, 4183).
2. **Written as asked, but item 2's claim is wrong.** When Unity locks, it sets `writes_locked_hint` to true (ScreenSaverDBusManager.cpp 155/167). `SyncLockedHint` then writes LockedHint=yes to `login_proxy_`, the session picked by the rule the design copies: XDG_SESSION_ID, otherwise User.Display (GnomeSessionManager.cpp 126–155, 303–330). If the stamp named a wrong session (an ssh XDG_SESSION_ID after `compiz --replace`, or a Display that points at xrdp), Unity's LockedHint went to that wrong session too. The real session's LockedHint stays "no". Here is the path: that wrong session ends, Unity restarts (for example unity7.service, now on the Display path), row 7 sees the stamped session gone and LockedHint false, and it removes the stamp. A screen that really is locked comes back unlocked. That fails open, and it is new: today any stamp prompts. LockOnTakeover cannot catch it, because nothing in logind shows the real session as locked.
3. **Met.** One 1 s deadline; running out gives row 8.
4. **Met.** Row 0 only for NOENT.
5. **Met.** NoSuchSession is matched by error name.
6. **Met.** std types and local enums only. The header includes only `<string>`, and the test target is xless (tests/CMakeLists.txt:291).

**Coordinator constraints**
- **Same-session re-lock** (rows 6 and 1, SIGSEGV/SIGKILL, unity7.service restart recorded): kept.
- **Autologin stamp in ~/.cache (LP #1600389):** kept, subject to condition 2 below.
- **Version +unity25 after +unity24:** fine.
- **Any doubt prompts:** holds except the path above.
- **Measured case R1–R3:** the fix still works. unity7.service has no XDG_SESSION_ID, so the id comes from the Display path, Display named the new session (README §4), and LockedHint was "no" at start.

**Clarity:** the revision 2 body plus revision 3's overrides is clear enough to implement from, once item 2's claim is corrected.

**Conditions (revision 4 can be a delta)**
1. **Store the id only when the session really is Unity's display.** At startup, within the same deadline, read login1 `Session(id).Display` and require it to equal Unity's `$DISPLAY`. If it does not match, or the read fails, the id is "unknown": the stamp is written empty (row 3) and row 5 applies. This closes the ssh and xrdp cases.
   - Add a gtest case for it.
   - The R sequence on target must show row 7 being reached, to prove LightDM fills in the session's Display. If it is empty there, the fix silently becomes always-prompt.
2. **At startup, call `AutomaticLogin()` once.** Use that one value both to choose the stamp path and for row 1. With two calls that answer differently (one times out), the ids could be compared on a cache-dir stamp, and that stamp would be removed by row 7, which breaks LP #1600389.
3. **Correct item 2's text.** LockedHint only helps when some other locker marked the real session locked. It is not the guard against a wrong session; condition 1 is.

Sources: unityshell.cpp 512–522, 4132–4220, 4290–4310; GnomeSessionManager.cpp 100–155, 275–330, 756–790; ScreenSaverDBusManager.cpp 155, 167; tests/CMakeLists.txt 291; UnityshellPrivate.h.
