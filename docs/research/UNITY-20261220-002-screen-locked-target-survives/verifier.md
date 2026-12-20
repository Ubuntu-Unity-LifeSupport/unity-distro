# UNITY-20261220-002: independent verification

## Pass 1 (2026-12-20, unity 7.7.1+26.04.20260306-0ubuntu3+unity25, source 49476adf, deb sha256 0d22a5e6...)

**Verdict: PASS**
**review_status: REVIEWED** (not INDEPENDENTLY_REPRODUCED: no VM; target logs were read, not reproduced)
**Finding: PATCH_CORRECT**
independent_reproduction_required: false (fails closed; R1–R3/C3 and T1b/T1c logs are consistent)

### 1. Root cause and layer
- Cause confirmed. Before the fix, startup was `g_file_test(GetLockStampFile()) → PromptLockScreen()` (removed hunk at unityshell.cpp:4540). The stamp carried no session identity.
- logs/07: the new Unity's (pid 14750) first event is `OnLockRequested arg=1` at 05:39:05, before `LockOnTakeover` (05:39:07).
- C3 (logs/06, logs/07 pid 18700): with the stamp removed there is only `LockOnTakeover` and no lock. This isolates the stamp as the cause.
- Layer: unityshell owns the stamp's write, remove and check. Option (B) correctly rejected (README §6).

### 2. Code vs DESIGN rev 4 rows 0–8 and implementation conditions
- **`DecideLockStamp`** (UnityshellPrivate.cpp, new lines ~83–112): rows 0–8 in the design's order.
  - Row 7 needs GONE/CLOSING **and** `LockedHint == NO`.
  - UNKNOWN, ERROR and ALIVE all fall to row 8.
  - Row 5 uses `IsPlainSessionId(current)`, so `""` vs `""` goes to row 3 first, then row 5. It never reaches row 6 or 7.
- **AutomaticLogin.** Called once at unityshell.cpp:4304, before the deadline at :4305. The same value picks the stamp path (`GetLockStampFile(automatic_login)`, :4371) and decides row 1. `SaveLockStamp` and removals keep the live `GetLockStampFile()` (:4184, :4206).
- **One 1 s deadline.** `RemainingMs(deadline)` bounds every login1 call through `Login1Call`; a spent deadline returns nullptr, which maps to UNKNOWN or ERROR.
- **Display.**
  - It is read on the path returned by GetSession (XDG_SESSION_ID branch) or by User.Display (else branch); the path is never built by hand.
  - It is compared with `g_getenv("DISPLAY")` via `SameXDisplay`, which strips only a trailing `.N` on both sides.
  - Both raw strings are on the INFO line (:4368).
- **NoSuchSession** is matched by `g_dbus_error_get_remote_error` name. A local timeout error gives `""`, so ERROR and a prompt.
- **Row 0 only for `G_FILE_ERROR_NOENT`**; any other read error is UNREADABLE (row 2).
- **Fail-open hunt.** No reachable fail-open path found:
  - Bus NULL → stamped UNKNOWN → row 5 or 8.
  - The stamped lookup is skipped only for conditions already decided by rows 1–6.
  - Stamp content is checked for the plain-id form before it reaches D-Bus.
  - `State` read failure → ERROR.
  - Empty `file_path` → row 0, the same as the old `g_file_test("")`.
  - Under autologin, unreadable or EISDIR stamps prompt (row 1), as before.
- **Refs and leaks.**
  - The floating `params` is sunk when the deadline is spent.
  - Each reply and value is unref'd.
  - Borrowed `&o`/`&s` pointers are used before their parent is unref'd.
  - The bus is unref'd.

### 3. Tests
- **Logged run** (unit/test-fix.log): "16 tests from 2 test suites ran", "[ PASSED ] 16 tests", "test exit 0". No skips.
- **What ran:** 11 new LockStamp cases plus 5 existing ones (DeltaRestrainment ×4, TestCreateActionString).
- **My rerun:** I re-ran it in `/srv/build/B-1220-002/ut`. The five changed files there are sha256-identical to 49476adf. Result: 16 ran, 16 PASSED, 11 LockStamp cases listed.
- **Coverage:** every row, both arms of row 7 (GONE/CLOSING), all four row-8 inputs (ALIVE, ERROR, UNKNOWN, hint YES/UNKNOWN), the id format and the Display forms.
- **Mutations:** m1–m4 each build, run and fail with exit 1 (ut-run.log; test-m*.log show the named assertions).
- **Gap (non-blocking).** The glue mappings in unityshell.cpp have no gtest:
  - error name → GONE;
  - NOENT → MISSING;
  - spent deadline → UNKNOWN;
  - the Display read.

  Only the GONE mapping can open the lock. It is proven on target (T1b, T1c row 7 against a real ended session), and EACCES → row 2 is proven by T5 mode000. CLOSING, a spent deadline and LockedHint YES are unit-level only.

### 4. Target matrix
- **T1b (logs/15, test build)** and **T1c (logs/20, gate debs)** both meet DC condition 4:
  - "Lock stamp session … Display ':0', DISPLAY ':0'", then "row 7: removed";
  - next session LockedHint=no, IsLocked false (checked about 38 s after Unity started);
  - stamp gone.
- **Gate debs installed** (logs/19): dpkg -i and dpkg -V rc 0; unity deb sha 0d22a5e6d7347618 matches the manifest.
- **T2** (logs/16; logs/20 gate SIGSEGV): SIGSEGV and SIGKILL give row 6, prompt, back locked. A unity7 restart gives row 0 (the destructor removed the stamp) and is re-locked by LockedHint. Invariant 1 holds.
- **T5** (logs/18): empty → row 3, `../3 x` → row 4, live ssh session 13 → row 8, mode 000 → row 2. Each locked.
- **T3** (logs/17): AutomaticLogin=false on LightDM, so row 1 is not exercised on target. Code review: under autologin the decision is "stamp present → prompt", the same as the old code.
- **T1** (logs/12): correctly excluded. The session was never locked (LockedHint=no, Unity not on the bus).

### 5. Build identity
- **Manifest vs git:** source_commit 49476adf and tree c69a91c2 match `git rev-parse`; task_id is UNITY-20261220-002. All artifact sha256 values match the manifest.
- **Tarball:** the tar.xz extract vs `git archive 49476adf` gives `diff -rq` rc 0.
- **Build log:** sbuild "Status: successful", Build-Time 462.
- **Version:** +unity25 > +unity24 (dpkg --compare-versions); +unity24 is the live top version in dists/resolute.
- **Debs vs +unity24 pool debs (7 packages):**
  - file lists are identical;
  - maintainer scripts and conffiles are identical;
  - control files are identical apart from the version.
  - md5 differences are binaries, changelogs and 30 PNGs. The same 30 PNGs also differ between +unity23 and +unity24 (build noise).
- **libunityshell.so:** dynamic symbols only add `CheckLockStampAtStartup`, `GetLockStampFile(bool)` and `impl::{IsPlainSessionId,SameXDisplay,DecideLockStamp}`. It contains "org.freedesktop.login1.NoSuchSession" and "Lock stamp at startup"; +unity24 does not.
- **libunity-core:** dynamic symbol list unchanged.

### 6. Diff scope
`git diff 401b99e4 49476adf` touches 6 files, all for this change. Nothing outside plugins/unityshell, the test file and d/changelog. The changelog trailer is UTC (05:08:08 +0000).

### Non-blocking observations (record notes)
1. **Signal ordering vs comment.** `session_->locked` is connected (:4530) before `CheckLockStampAtStartup()` (:4543), and the comment at :4298 says "no lock can be taken before lock_stamp_session_ is set"; DESIGN said the lookup comes "before `locked` is connected". If a lock fired in between, the stamp would be written empty, which means row 3 next time. That fails closed, so it is harmless.
2. **Unchecked GVariant types.** `Login1Property` does not check the inner type. A non-boolean LockedHint would read as NO, and a non-string Display would be a NULL `std::string`. login1's interface fixes `b` and `s`, so this is theoretical only.
3. **`g_bus_get_sync`** is not bounded by the deadline (the system-bus singleton is normally already connected).
4. **Record wording.** README §7 says "The package's full test suite runs in the test build (section 8)", but §8 and debian/rules:33 say `-DENABLE_UNIT_TESTS=OFF`. The DESIGN test-plan item "full unity test suite with counts" was therefore not run. Correct the sentence. The suite this change touches, `test-unityshell-private`, did run in full.
5. **Evidence JSON** (`~/coordinator/evidence/UNITY-20261220-002.json`) still shows the branch as b/UNITY-20261220-002 and resume_state as "INVESTIGATING". Update it to the -u25 branch, 49476adf and the current state before the gate.

### Not checked
- An independent before/after reproduction on a VM.
- A real automatic login (T3 cannot activate it on this LightDM).
- `compiz --replace`.
- A stamp naming a `closing` session on target.
