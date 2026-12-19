# UNITY-20261215-006: indicator-keyboard-service can block its stop for 90 s

```yaml
task_id: UNITY-20261215-006
package: indicator-keyboard
target_series: resolute
issue: local; indicator-keyboard.service sat in stop-sigterm for 90 s and was killed, so a logout took 90 s (once, UNITY-20261214-002 logs/16)
status: NOT_REPRODUCED
issue_search_result: NOT_FOUND
source_version: 0.0.0+19.10.20240924-0ubuntu1+unity4
binary_version: 0.0.0+19.10.20240924-0ubuntu1+unity4
source_commit: 5d6a8c57443061f624258c43d39fc7cee36bb759 (Ubuntu-Unity-LifeSupport/indicator-keyboard unity/resolute)
observed: >
  At a logout on target2 (UNITY-20261214-002 logs/16, after `ibus-daemon --replace --panel disable --xim`
  had replaced the session's daemon), indicator-keyboard.service stayed in stop-sigterm until systemd killed
  it at 90 s. During the wait the main thread was in futex_do_wait with SIGTERM blocked in its signal mask.
expected: the service exits within a fraction of a second of SIGTERM, as in every other stop measured.
reproduction: not reproduced; 0 of 9 rounds of the logs/16 sequence on target (see "Reproduction")
evidence: evidence/ (b-hang-observation.txt, sigstate.txt, loop1.log, round-R1.txt, existing-fix-discovery.txt)
root_cause: see "Root cause" (supported by the one observation and the source; no stack)
invariant: a SIGTERM to indicator-keyboard-service ends its main loop whatever the main thread is doing
existing_fix_result: NOT_FIXED
design_challenger_required: UNKNOWN
design_review_result: NOT_STARTED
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
the main thread inside such a part, the handler waits for a mutex its own thread holds: a futex wait that
only SIGKILL ends.

FACT, the one observed hang (evidence/b-hang-observation.txt, B, target2, during the 90 s wait): the main
thread (40226) was in `futex_do_wait`, and its signal mask had SIGTERM blocked (`SigBlk: 0000000000004000`,
bit 14). The kernel blocks a signal while its handler runs (the handler is installed without SA_NODEFER).

FACT, baseline (evidence/sigstate.txt, target, a healthy instance of the same version): `SigBlk` is 0,
SIGTERM is caught by a plain handler (`SigCgt` bit 14), no signalfd is open.

INFERENCE: during the hang the main thread was executing the SIGTERM handler and waiting on a futex. In
that handler the only lock taken is the GMainContext mutex (the `loop = null` in `down()` drops a
reference; `up()` still holds one, so nothing is freed). So the wait was the self-deadlock above. A
stack would confirm it; none was captured.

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

## Existing fix

NOT_FIXED (evidence/existing-fix-discovery.txt): Ubuntu's newest indicator-keyboard
(0.0.0+19.10.20240924-0ubuntu4 in the devel series) still has the handler; the changes after 0ubuntu1 are
rebuilds and a build dependency. No report of a stop hang in Launchpad or Debian. Ayatana's
ayatana-indicator-keyboard was rewritten in C in 2021 (b85daf9) and uses `g_unix_signal_add` for SIGINT
only. In the same family, indicator-sound and indicator-messages use `g_unix_signal_add (SIGTERM, ...)`;
indicator-session, -datetime and -power install no handler.

## Candidate approach (no code before the Design Challenger)

Replace the plain signal handler with `GLib.Unix.signal_add (Posix.SIGTERM, ...)` (g_unix_signal_add),
whose callback runs in the main loop and calls `down()` there; this is the pattern indicator-sound and
indicator-messages already use. The handler GLib installs only writes to a wakeup pipe. Alternative:
install no handler (default action terminates), as indicator-session does. After the loop `main()` only
returns 0 (`lib/main.vala:1379-1381`), so the difference is the exit status: a clean 0 instead of death by
SIGTERM, which systemd also accepts as a clean stop.

Test plan to be settled with the DC: a deterministic check that SIGTERM ends the service while its main
loop is busy (repeated SIGTERM during a high event rate, passive measurement only), the logs/16 sequence,
logout and poweroff, the input-source switching that indicator-keyboard serves.
