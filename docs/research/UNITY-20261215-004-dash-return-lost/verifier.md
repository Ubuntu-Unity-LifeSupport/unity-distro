# UNITY-20261215-004 Verifier (2026-12-19)

Reviewed: unity aca5c04..a5c6572d, card at 2388ee6, ut/, build-unity23-b, logs.

**Verdict: PASS** (finding: `PATCH_CORRECT`)
**Review status: REVIEWED.** I did not reproduce anything on target. That would need a VM, which I am not allowed to operate. `independent_reproduction_required: true` still applies.

I reran the unit tests once in the existing chroot. Before that I checked that the source in `/srv/build/B-1215-004/ut/src` matches a5c6572d byte for byte (same blobs for `dash/DashView.cpp`, `DashView.h`, `ScopeView.cpp`, `ScopeView.h` and `tests/test_dashview.cpp`). Result: 19 of 19 passed, none skipped or disabled, runner exit status 0. My output is in `ut/results/13-verifier-rerun.txt`. The recorded logs `ut/results/10` and `12` show 19 passed but do not record the exit status; this rerun fills that gap.

**Coordinator's question on d4 and d2: your reading is right, with one caveat.**
- **d4 (logs/87):** Unity's `Search("xterm")` reply arrives at +10.531 s after the Return (Return at epoch 1797690161.764), so after the 10 s deadline. The D-Bus capture runs until +11.05 s and contains no Activate calls.
  - Caveat: the "NO PROCESS" check ran at +10.216 s, before the reply. The no-launch claim therefore rests only on the D-Bus record, which covers 0.52 s after the reply. That is enough, because in d1 and d2 the Activate followed the reply within 6 ms. But d4 is weaker evidence than d8, which kept watching for 36 s.
- **d2 (logs/83):** a natural first search, reply at +6.261 s, one Activate from Unity at +6.267 s, one xterm (PID 4415). The 300 ms window had expired at about +0.01 s with nothing to activate, so this launch could only have come from the pending path. That makes d2 a valid 5–10 s positive run.
  - Note for the record: DC condition C-c asked for a run with the Applications start delayed about 7 s. d2 is a natural slow start instead, which arguably replays k1 more faithfully.

**1. Does the diff match the design (revisions 2 and 4, DC conditions)?** Yes.
- `ScopeView::ActivateFirst` now returns true on both activation paths and false otherwise (ScopeView.cpp:1000–1038). No other override exists in the tree.
- A pending Return is stored as (scope id, text, Return time). `search_in_flight_` (DashView.cpp:1152) is the design's `pending_search_` under another name.
- **C1:** when the 300 ms path re-arms, it rebuilds the deadline from the stored Return time (`SetPendingActivation(return_time)`, DashView.cpp:1395 and 1417–1424) and never restarts it at the full 10 s.
- **C2:** with partial results, the 300 ms timer still activates them, as upstream does.
- **C4:** the key and mouse cancels are the very first statements of `FindKeyFocusArea` and `FindAreaUnderMouse` (DashView.cpp:1579 and 1763).
- **C-a:** a pending Return is dropped on resume (`resuming_connection_`, DashView.cpp:181).
- **C-d:** `MAX_PENDING_ACTIVATION_TIMEOUT` is 10000 ms, and the changelog says 10 s.
- Other cancels: text change (`OnSearchChanged`), scope switch (`OnScopeBarActivated`), dash close (`AboutToHide`). A second Return replaces the pending one (`OnEntryActivated` cancels first).
- Beyond the design text, harmless: `KeepsPendingActivation` also exempts the `ISO_Level5_Shift` and `Mode_switch` modifier keys.
- Cosmetic: the `resuming_connection_` line was inserted between the existing comment "If nux resets the focus…" and the code it describes, so that comment now sits above the wrong statement (DashView.cpp:180–181).

**2. Counterexamples and lifetime: none found that cause a wrong launch.**
- Every hand-off is covered by a cancel: scope switch, `AboutToHide`, programmatic text changes (the PERFORM_SEARCH reply, the neko text cleared), and Escape (it either clears the text or closes the dash).
- The neko path returns before any pending Return is set.
- `ForceLiveSearch` only runs after a hide or a scope switch, both of which cancel. `PerformSearch` renews the cancellable, so `search_in_flight_` always names the latest search.
- `search_in_flight_` can go stale:
  - when a finish arrives for a scope that is no longer active (it is not cleared, DashView.cpp:1173–1176);
  - when ScopeView's reconnect re-search runs with no callback.

  The worst case is a pending Return that the deadline drops with no launch, which is today's behaviour. Each scope activation also overwrites `search_in_flight_` with a new search.
- `ActivateFirstOrWait` is reached only with a valid view: `OnEntryActivated` checks `IsValid()`, and the timer requires the pending Return to match `CurrentSearch()`.
- Lifetime is safe: both timeouts are `UniquePtr` members of DashView, and the `connection::Wrapper` disconnects in the destructor. Resetting a timeout inside its own callback follows the existing `activate_delay_` pattern.
- Auto-repeat Return restarts the deadline on each repeat. The design accepts this (DC 10).

**3. Unit tests: they establish the claims, with three gaps.**
- Both lost paths have their own tests (`ReturnAfterWindow…` and `ReturnInsideWindow…`). The mutation results match the code: m5 (no 300 ms re-arm) fails `ReturnInsideWindow…`, and m6 (no resume cancel) fails exactly `PendingReturnDroppedOnResume`.
- **Gap, undisclosed deviation from C3:** the tests stub `ActivateFirst` with a test ScopeView that just reports a flag, instead of the required proxy with `application://` rows and counted `Activate` calls (DESIGN.md:182). The new true/false return of `ScopeView::ActivateFirst` is therefore not unit-tested. Target runs d1 and d2 exercise both branches.
- **Gap:** no test or mutation checks C1 (deadline not restarted at full length on re-arm).
- **Gap:** scope switch, wheel and double click have no unit test; target cases W6, W7 and W11 cover them.
- Harness-only changes are outside the patch and disclosed (README §5): the C++17 switch, `-Wno-error=incompatible-pointer-types` (in `build.sh`) and the icon copy.
- The package build does not run the tests (`-DENABLE_UNIT_TESTS=OFF`); this is stated in the design.

**4. Target logs: they support README §6.**
- **Original failure on +unity22:** k1 (logs/61) — reply at +7.689 s, no Activate calls, nothing launched.
- **d1:** reply +3.770 s, Activate +3.776 s.
- **d3:** Activate +2.149 s.
- **d8 (deadline run):**
  - reply at +12.538 s;
  - no Activate calls through +36.6 s, and no new xterm after 25 s more;
  - shots/95-d8-late.png shows the XTerm and UXTerm results;
  - the 13 s override was in effect: the Applications scope took 14.48 s to activate (logs/96).
- **Warm cancels on this build (logs/84):** I rebuilt the W10 and W11 timelines. Each pending Return was cancelled about 0.3 s after it was made, the reply came at +1.84 s and +1.56 s, and no Activate followed.
- **Labels are honest:** runs 89, 91 and 93 are INCOMPLETE and are not used for any claim. Run 81 from W10 on is marked INVALID; its W20 "new xterm 0" falls inside that range.

**5. Build record: binds to the final source.**
- The manifest's source commit is a5c6572d, and its `source_tree_hash` e29aed8e equals a5c6572d's tree.
- The sbuild log sha256 8b13874d… matches the manifest. The chroot tarball sha256 604510aa… matches the README. The extra packages are nux +unity3. The log ends "Status: successful".
- The unity deb's sha256 f518a2a4… matches what was installed on target (logs/72), and `dpkg -V` is clean.
- Changelog: it names Launchpad bug 1154364 as plain text with no `LP:` closer, states the stale-results limit, and uses a UTC trailer (13:39:54 +0000, before the 13:43 build start).

**6. Regressions against +unity22: none seen.**
- The ordinary cases (W1, W12–W18, W20) behave the same on +unity22 (logs/62) and on this build (logs/81 W1–W9 plus logs/84).
- The only differences are intended: W2 (pending, then finish) and W8 (pending, then Shift) now launch, and W11 now cancels.
- Lock smoke (logs/82) gives the same results as the +unity22 control.

**Documentation fix needed:** README §5 "Known limits", the "Slow first search" item, contradicts itself. It says k1's 7.96 s case is now covered, then lists "the k1-like 7.96 s case" as still launching nothing. d2 shows it is covered.

**Missing proof (none blocks this verdict):**
- No independent before/after reproduction on target.
- No unit test for C1, and the C3 test-double deviation is not disclosed.
- The d4 no-launch evidence relies on 0.52 s of D-Bus capture after the reply.
- Not tested: an IME pre-edit committed with Return, and the lock from outside Unity (a known limit).
- I did not rerun the mutations; I reviewed their recorded results.
