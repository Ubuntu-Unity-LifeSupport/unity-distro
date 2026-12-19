# UNITY-20261215-006: indicator-keyboard-service can block its stop for 90 s

```yaml
task_id: UNITY-20261215-006
package: indicator-keyboard
target_series: resolute
issue: local; indicator-keyboard.service sat in stop-sigterm for 90 s and was killed, so a logout took 90 s (once, UNITY-20261214-002 logs/16)
status: REPRODUCED (mechanism, on a test program)
issue_search_result: NOT_FOUND
source_version: 0.0.0+19.10.20240924-0ubuntu1+unity4
binary_version: 0.0.0+19.10.20240924-0ubuntu1+unity4
source_commit: 5d6a8c57443061f624258c43d39fc7cee36bb759 (Ubuntu-Unity-LifeSupport/indicator-keyboard unity/resolute)
observed: >
  At a logout on target2 (UNITY-20261214-002 logs/16, after `ibus-daemon --replace --panel disable --xim`
  had replaced the session's daemon), indicator-keyboard.service stayed in stop-sigterm until systemd killed
  it at 90 s. During the wait the main thread was in futex_do_wait with SIGTERM blocked in its signal mask.
expected: the service exits within a fraction of a second of SIGTERM, as in every other stop measured.
reproduction: the service hang itself was not reproduced on demand (0 of 9 logs/16 rounds, 0 of 16 timed SIGTERMs); the mechanism was reproduced on a test program 3 of 3 (evidence/mechanism/), and B's SigBlk observation ties it to the service
evidence: evidence/ (b-hang-observation.txt, sigstate.txt, loop1.log, round-R1.txt, stress-S1-S2/, S3-stats.txt, existing-fix-discovery.txt)
root_cause: see "Root cause" (supported by the one observation and the source; no stack)
invariant: a SIGTERM ends indicator-keyboard-service promptly whatever the main thread is doing
existing_fix_result: NOT_FIXED
design_challenger_required: true
design_review_result: APPROVE (round 2; dc-round1.md, dc-round2.md)
architectural_task: false
unknowns:
  - a stack of a hung instance (none captured; the condition did not recur on target)
  - how often the window is hit in normal logouts and shutdowns (the stop is otherwise 0.2-0.3 s)
```

## Root cause

FACT, source (`lib/main.vala:1375` at 5d6a8c5, in the code since 2013, Ubuntu's
0.0.0+13.10.20130822.4-0ubuntu1):

```vala
Posix.signal (Posix.SIGTERM, (code) => {
    Service.service.down ();
});
```

`down()` (`lib/main.vala:289-293`) calls `MainLoop.quit()`, that is `g_main_loop_quit()`, from inside the
signal handler. In GLib 2.88 `g_main_loop_quit()` starts with `LOCK_CONTEXT (loop->context)`, a
`g_mutex_lock()` of the GMainContext's non-recursive mutex (`glib/gmain.c:4746`, `LOCK_CONTEXT` at
`gmain.c:307`). It is not async-signal-safe. The main thread holds that mutex in parts of every main loop
iteration (prepare, query, check; it is released around poll and dispatch). When SIGTERM is delivered to
the main thread inside such a part, the handler waits for the default-context mutex, typically held by its
own thread: a futex wait that only SIGKILL ends.

FACT, the one observed hang (evidence/b-hang-observation.txt, B, target2, during the 90 s wait): the main
thread (40226) was in `futex_do_wait`, and its signal mask had SIGTERM blocked (`SigBlk: 0000000000004000`,
bit 14). The kernel blocks a signal while its handler runs (the handler is installed without SA_NODEFER).

FACT, baseline (evidence/sigstate.txt, target, a healthy instance of the same version): `SigBlk` is 0,
SIGTERM is caught by a plain handler (`SigCgt` bit 14), no signalfd is open.

**Strength of the evidence.** The hang is not reproduced on demand (see "Reproduction"). That the hang
was this deadlock is an inference from two facts: the main thread's SigBlk during the hang and the code
of the handler. No stack or core of a hung instance exists.

INFERENCE: during the hang the main thread was executing the SIGTERM handler and waiting on a futex. In
that handler the only call that can wait is `LOCK_CONTEXT` in `g_main_loop_quit`: both `g_return_if_fail`
checks pass, `g_wakeup_signal` is a write to an eventfd, `g_cond_broadcast` never waits, and the
`loop = null` in `down()` drops a reference while `up()` still holds one, so nothing is freed and no
malloc lock is involved. So the handler blocked on the default-context mutex. The holder is most likely
the main thread itself (interrupted inside its iteration), but could be another thread, for example the
gdbus worker holding it while waiting for a lock the interrupted main thread holds; the fix is the same.
Supporting detail in the same observation: the gdbus thread (40381) was also in futex_do_wait, where a
healthy gdbus worker sits in poll (as in both captured rounds of evidence/stress-S1-S2/, S1-12 and S2-2). A stack would confirm it;
none was captured.

Why rare: the handler has to land in the short locked part of an iteration. A busy main loop at logout
(here: the ibus daemon replaced, reconnects and property updates) makes that more likely; the replace
itself is not needed for the mechanism.

## Reproduction

The logs/16 sequence on target (published stack: indicator-keyboard +unity4, unity-settings-daemon
+unity19, ibus 1.5.34~rc2-1ubuntu0.1, im-config default), evidence/ikhang.sh: start
`ibus-daemon --replace --panel disable --xim` from ssh against the session's daemon, log out with
Logout(1), and watch indicator-keyboard.service; on a stop-sigterm longer than 3 s capture the threads'
wchan and kernel stacks, a core (gcore) and a backtrace.

- R1 and loop1 (evidence/ikloop.sh): 9 rounds, the even ones after the hangseq preamble of
  UNITY-20261214-002 (kill ibus-daemon, `ibus-daemon -drx` from ssh, kill it, restart lightdm).
- Result: 0 of 9. indicator-keyboard stopped in 0.2-0.3 s every time; nothing was captured.

## Mechanism reproduction (test b, test program only)

**The service hang itself was not reproduced on demand; the mechanism was reproduced on a test program,
and B's SigBlk observation ties it to the service.**

evidence/mechanism/: `sigtoy.c` is a standalone GLib program (never the service) whose loop iterates
every 1 ms; mode `signal` installs indicator-keyboard's pattern (`signal (SIGTERM, ...)` calling
`g_main_loop_quit`), mode `unix` uses `g_unix_signal_add`, mode `default` installs nothing.
`term-in-check.bt` (bpftrace `--unsafe -B line`, no `-p`, filtered on the program's name) sends one SIGTERM at
the entry of the static `g_main_context_check_unlocked`, which `g_main_context_iterate_unlocked` calls with
the context lock held (gmain.c; the poll relocks before it). The symbol came from the libglib debug file of
build-id c26be71d, placed on target for the test and removed afterwards; `count.bt` checked the probe first
(841 hits in 2 s). `mechanism.sh` looks at the program 5 s later.

| mode | runs | result |
|---|---|---|
| `signal` (the service's pattern) | 3 | 3 of 3 still running 5 s later: main thread in `futex_do_wait`, kernel stack in `futex_wait`, SigBlk `0000000000004000`, no signal pending; ended with SIGKILL |
| `unix` (`g_unix_signal_add`) | 3 | 3 of 3 "loop ended", exit status 0 |
| `default` (no handler) | 3 | 3 of 3 ended by SIGTERM at once, status 143 |

READY_FOR_FIX was authorized on this evidence by C (2026-12-19): the service hang itself was not
reproduced on demand; the mechanism was reproduced on a test program, and B's SigBlk observation ties it to
the service.

The `signal` result is the signature B read from the hung service (main thread in futex_do_wait, SigBlk
0x4000), produced deterministically by a SIGTERM that lands while the main thread holds the context lock.

## Stress runs on the stock build (+unity4)

evidence/sigstress.sh: repeated `systemctl --user restart indicator-keyboard.service` (systemd's SIGTERM to
the running instance) while a background job switches the current input source with gsettings.

- **S1** (SIGTERM 1-2 s after the previous start, switching without pause; evidence/stress-S1-S2/): 19 of 22
  stops took 5-51 s. Not the deadlock: the main thread was in poll, SigBlk 0. The core of round 12 (with
  indicator-keyboard-dbgsym) shows the service's loop running the name-appeared callback
  `handle_keyboard_name_appeared` (`lib/main.vala:1292`), which calls `Bus.get_proxy_sync` on
  `org.gnome.SettingsDaemon.Keyboard`; the flood kept unity-settings-daemon too busy to answer, so the
  call waited for GDBus's 25 s timeout. The handler had run (`g_main_loop_quit` succeeded: the main thread
  held no lock of the default context inside the synchronous call), but the loop could only end after the
  call returned. Two such calls in a row gave 50 s.
- **S2** (SIGTERM 6-8 s after the start, same flood): the same, now in `handle_unity_name_appeared`
  (`Bus.get_proxy_sync` on `com.canonical.Unity`), about 45 s per stop.

- **S3** (switching every 0.1 s so the peers answer; SIGTERM 1-2 s after a readiness check on the
  service's bus name, which in most rounds ran into its 60 s limit, so SIGTERM came about a minute after
  the start): 16 stops, mean 0.015 s, max 0.033 s, none slow, no timeout (evidence/S3-stats.txt, from the
  user journal; the script's own log was in /tmp and lost at the next reboot). Stopped early for the
  publication of UNITY-20261219-001.

Across the logout rounds and S3, 25 SIGTERMs to a started service: 0 deadlocks. S3's readiness check
itself is unverified, and its SIGTERMs came about a minute after the start, to a service long past its
startup, with the input-source switching as the only load.

FACT from these: a SIGTERM that lands while the service is inside one of its synchronous proxy calls takes
effect only when the call returns, up to 25 s per call. This is a second, smaller way the stop can be slow;
it needs an unresponsive peer, which only the flood produced here. Relevant to the choice below:
`g_unix_signal_add` dispatches in the main loop too, so it would wait for such a call the same way; with
no handler the default action ends the process at once.

## Existing fix

NOT_FIXED (evidence/existing-fix-discovery.txt): Ubuntu's newest indicator-keyboard
(0.0.0+19.10.20240924-0ubuntu4 in the devel series) still has the handler; the changes after 0ubuntu1 are
rebuilds and a build dependency. No report of a stop hang in Launchpad or Debian. Ayatana's
ayatana-indicator-keyboard was rewritten in C in 2021 (b85daf9) and uses `g_unix_signal_add` for SIGINT
only. In the same family, indicator-sound and indicator-messages use `g_unix_signal_add (SIGTERM, ...)`;
indicator-session, -datetime and -power install no handler.

## Design (Design Challenger: REVISE, then APPROVE; dc-round1.md, dc-round2.md)

**Change: remove the handler** (delete `lib/main.vala:1375-1377`), so SIGTERM takes its default action and
ends the process at once, as in indicator-session.

Why not `GLib.Unix.signal_add (SIGTERM)` → `down()`: its callback runs in the main loop, so a SIGTERM that
lands while the service is inside one of its synchronous `Bus.get_proxy_sync` calls still waits up to 25 s
for the call (S1/S2), which breaks the invariant above. Removing the handler meets it whatever the main
thread is doing.

Nothing is lost on the way out (FACT, lib/main.vala at 5d6a8c5):
- `down()` only quits the loop; after `up()` `main()` returns 0 (1379-1381); no destructor, no saved state,
  no ibus or panel cleanup; the session bus drops the service's name when the connection closes;
- GSettings writes (`set_uint ("current")`, 374, 756, 769) go to dconf asynchronously; `main()`'s return does
  not flush them either (no `g_settings_sync`), so neither exit is safer for them;
- systemd counts death by SIGTERM as a clean stop: `Restart=on-failure` does not restart it, as for exit 0;
- SIGINT is not caught today (SigCgt) and stays as it is;
- no package test uses the handler: tests/main.vala builds its own Service against a test bus and never
  runs `main()`.

Package: indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity5 (+unity1 to +unity4 are already in our
archive), one commit on Ubuntu-Unity-LifeSupport/indicator-keyboard unity/resolute (format as the earlier
+unityN).

Out of scope, proposed as a separate task: the synchronous `Bus.get_proxy_sync` / proxy calls on the main
loop (lib/main.vala:229, 1276, 1292, 1306, 1342). With the handler gone they no longer delay a stop; they
block startup and the menu while a peer does not answer.

Tests and what each shows:
- a. **The fix itself:** on the running service SIGTERM is no longer caught (`SigCgt` bit 14 clear) and
  `nm -D` of the binary shows no `signal` import (line 1375 is the only use of `Posix` in lib/; the posix
  vapi stays in the build); with the gmain.c argument this is the proof that the deadlock cannot happen.
- b. **The mechanism (optional):** a standalone C program with the same `signal` → `g_main_loop_quit`
  pattern; a bpftrace uprobe sends it SIGTERM once while its main thread holds the context lock; expected:
  a hang with the main thread in a futex and SIGTERM in SigBlk, the signature observed. Run against that
  test program only, never against the service. Needs the libglib2.0 debug symbols (the probed
  `g_main_context_check_unlocked` / `g_main_context_query_unlocked` are static), bpftrace `--unsafe`, and
  preferably `signal_thread()` so the signal reaches the thread that holds the lock.
- c. **Stop timing (regression check, not proof):** 20 restarts idle and 20 under the S3 load, all under
  1 s; a short S1 flood, where stops are now immediate (5-51 s on the stock build).
- d. **Session exit:** 3 logouts and 3 poweroffs, indicator-keyboard's stop timed from the journal.
- e. **Normal behaviour:** the indicator shows; layout switching from the menu and with the keyboard
  shortcut; per-window sources; the switch to an xkb layout on lock; `kill -SEGV` restarts the service and
  `kill -TERM` leaves it stopped; the package's test suite passes in the build; the running instance is the
  new binary (no "(deleted)" maps).

## Candidate approaches considered before round 1

Replace the plain signal handler with `GLib.Unix.signal_add (Posix.SIGTERM, ...)` (g_unix_signal_add),
whose callback runs in the main loop and calls `down()` there; this is the pattern indicator-sound and
indicator-messages already use. The handler GLib installs only writes to a wakeup pipe. Alternative:
install no handler (default action terminates), as indicator-session does.

What `down()` does beyond a default SIGTERM exit (FACT, lib/main.vala at 5d6a8c5): only `loop.quit()`
and dropping the field's reference (`down()`, 289-293). After the loop `main()` returns 0 (1379-1381).
There is no destructor of Service, no saved state, no GSettings sync, and no ibus or panel cleanup on the
way out. So the two options differ only in the exit: status 0 through `main()`'s return (atexit handlers
run) versus death by SIGTERM, which systemd also counts as a clean stop and does not restart
(`Restart=on-failure`).

Packaging: indicator-keyboard is already in our archive (+unity1 to +unity4), so a fix would be +unity5,
not a first publication.

Test plan to be settled with the DC: a deterministic check that SIGTERM ends the service while its main
loop is busy (repeated SIGTERM during a high event rate, passive measurement only), the logs/16 sequence,
logout and poweroff, the input-source switching that indicator-keyboard serves.

## Implementation

indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity5: commit `308699d` on
Ubuntu-Unity-LifeSupport/indicator-keyboard `a/UNITY-20261215-006`, on `5d6a8c5`: `lib/main.vala`
-4 lines (the handler) and the changelog. Build: sbuild on chroot resolute-amd64-20261218T000000Z,
build-gate/ (the package's test passed).

## Tests

gate/target-test.txt: a (no signal import, SIGTERM not caught), c (stops 6-26 ms idle, under switching and
under the flood), d (3 logouts, 3 poweroffs, no delay), e (indicator, layout switching by menu action and
shortcut, per-window sources, kill -TERM / -SEGV), f (Unity's lock screen and light-locker with us and ru):
PASS (evidence/u5-tests.txt, u5-tests-addendum.txt, lock-tests.txt). Test b is the mechanism reproduction
above. Verifier: PASS (REVIEWED) in round 2 (verifier.md).
