# UNITY-20261215-006: Design Challenger, round 1 (2026-12-19)

REVISE

The diagnosis holds, but the design should switch to option (b), removing the handler, and the test plan needs to change. Findings below.

**1. Root cause (non-blocking, sharpen the wording).** I checked everything the handler does against gmain.c and the Vala code. The only call that can wait on a futex is `LOCK_CONTEXT` in `g_main_loop_quit` (gmain.c:4746, 307).
- The two `g_return_if_fail` checks pass, so nothing is logged and nothing allocates.
- `g_wakeup_signal` is a plain `write()` to an eventfd.
- `g_cond_broadcast` wakes waiters; it never waits.
- `loop = null` takes the refcount from 2 to 1, because `main_loop` in `up()` (main.vala:282-284) still holds a reference. Nothing is freed, so no malloc lock is involved.

So the futex is the default-context mutex. Two corrections to the card (README:61-64):
- The mutex may be held by another thread rather than by the main thread itself. Example: the gdbus thread holds the context mutex and waits on a connection lock that the interrupted main thread holds. The fix is the same either way, so the card should say "the handler blocked on the default-context mutex" rather than claim a self-deadlock.
- The card leaves out supporting evidence. In b-hang-observation.txt the **gdbus thread (40381) is also in `futex_do_wait`**. A healthy gdbus worker sits in poll. Being stuck on the default-context mutex while attaching a dispatch source is exactly what this deadlock predicts. Add it.

**2. Choose (b), not (a) (blocking).** The card's own invariant (README:21) is "ends its main loop whatever the main thread is doing". Option (a) breaks it in the S1/S2 case: the 25 s `get_proxy_sync` wait is no better than today. Option (b) meets it unconditionally. Nothing is lost on the way out:
- `main()` just returns after `up()` (main.vala:1379-1381). There is no destructor and no release of the D-Bus name; the bus drops it on disconnect.
- GSettings writes such as `set_uint("current")` (main.vala:374, 756, 769) go out through dconf asynchronously. A normal `main()` return does not flush them either, since there is no `g_settings_sync`. So neither option is safer here.
- systemd treats death by SIGTERM as a clean exit, so `Restart=on-failure` (data/indicator-keyboard.service.in) does not restart it, the same as exit 0.
- SIGINT is not caught today (sigstate.txt, `SigCgt`) and needs nothing.
- No package test depends on the handler. tests/main.vala builds its own Service against TestDBus and never runs `main()`.
- Sibling consistency is weak as an argument: indicator-session already does (b). The diff is deleting main.vala:1375-1377.

If (a) is kept anyway, the synchronous proxy calls must come into scope, or the invariant has to be weakened in writing.

**3. Test plan (blocking: say what each test proves).** Running the stress test after the fix proves nothing. The stock build already gave 0 deadlocks in 25 SIGTERMs (S3), so a fixed build passing looks the same. Stress is a regression check only. Minimum set:
- a. **Code-level check:** after the fix, `SigCgt` bit 14 is clear on the running service, and `signal`/`sigaction` no longer appear in its dynamic imports. Together with the gmain.c argument this is the actual proof.
- b. **Optional deterministic check of the mechanism:** a standalone C program using the same `signal` → `g_main_loop_quit` pattern. A bpftrace uprobe (`--unsafe`, with libglib dbgsym) on `g_main_context_check_unlocked` sends SIGTERM once while the lock is held. The expected result is a hang with `SigBlk 0x4000`, which reproduces the observed signature. Run it against the toy program, not the service, so the -1013-007 rule against crash-repro clients is respected.
- c. **Stop timing:** 20 restarts idle plus the S3 load (all under 1 s), and a short S1 flood (stops now immediate; on the stock build they were 5-51 s).
- d. **Session exit:** 3 logouts and 3 poweroffs, with the indicator-keyboard stop timed from the journal.
- e. **Normal behaviour:**
  - indicator visible;
  - layout switching from the menu and from the keyboard shortcut;
  - per-window sources;
  - switching to an xkb layout on lock (the `session.locked` handler);
  - `kill -SEGV` restarts the service; `kill -TERM` leaves it inactive;
  - `dh_auto_test` passes.

**4. Synchronous proxy calls (non-blocking).** With (b) they no longer delay a stop, so they belong in a separate task. They block the UI and startup, not the stop. That task should cover all the sites: main.vala:229, 1276, 1292, 1306, 1342.

**5. Card hygiene (non-blocking).**
- `sigstress-S3.log` does not exist; it was lost from /tmp. Only S3-stats.txt survives.
- README:19 does not list S3-stats.txt or stress-S1-S2/.
- S3's readiness check usually ran into its 60 s limit. So the check itself is unverified, and S3's SIGTERMs landed about a minute after start, on an otherwise quiet service. Say so when citing "25 SIGTERMs".

**6. Safety.** I see no hazard in (b). After the fix, confirm with a `(deleted)` check in /proc/PID/maps that the running instance is the new binary.

Files reviewed:
- /home/claude/work/a/unity-distro-1215-006/docs/research/UNITY-20261215-006-indicator-keyboard-stop-hang/README.md (at cf76baf)
- /home/claude/work/a/1215-006/src/ik/lib/main.vala
- /home/claude/work/a/1215-006/src/ik/data/indicator-keyboard.service.in
- /home/claude/work/a/1215-006/src/ik/tests/main.vala
- GLib 2.88 glib/gmain.c (tag 2.88.0)
