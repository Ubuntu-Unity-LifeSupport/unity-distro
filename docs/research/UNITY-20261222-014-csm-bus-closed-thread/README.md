# UNITY-20261222-014: the session manager aborts while the session ends at a reboot

Package: cinnamon-session 6.4.2-1+unity14 (on the published +unity13).

## Defect

At an ordinary reboot with a Unity session open the session manager
sometimes aborts: `csm-manager.c:510 phase_num_to_name: code should not be
reached` (once with `start_phase` first). Seen 3 times in 139 session ends
on the two test machines before this work.

What a user loses: nothing that works. The session was already ending and
the reboot goes on. The abort leaves a core dump during shutdown and a crash
report in /var/crash, for which a "system program problem" dialog is to be
expected after the next login (apport and update-notifier's setting are on;
whether the dialog came was not observed).

## Cause

The session manager ends its phases from two threads at the same time.

- `main()` makes a GSettings object before it first asks for the session
  bus. The dconf backend starts a worker thread, which opens the session bus
  itself. GDBus's shared session connection then belongs to whichever thread
  made it first, and its "closed" signal is emitted in that thread.
- The manager's handler for "closed", `on_bus_connection_closed()`, removes
  the D-Bus clients and through that can call `end_phase()`.
- So in a session where dconf's worker made the connection first, the bus
  going away at a reboot runs `end_phase()` on the worker thread, while the
  main thread ends the same phases. Nothing is locked. When both pass
  END_SESSION, the phase counter is incremented twice and goes past EXIT.

This is upstream's code: `main()`'s order, the handler and `end_phase()` are
the same in linuxmint/cinnamon-session 6.6.4 and 6.8.1. gnome-session takes
the bus before any GSettings object and is not exposed in this way.

Seen in the real session manager, without provoking anything, by kernel
uprobes on the two functions during 60 reboots of the published +unity13
(gate/target-test.txt): the handler was called in 26 sessions, in 4 of them
on the thread "dconf worker"; in one of the 4 that thread then ran
`end_phase()` three times, 0.20 s after the main thread's own call. None of
the 60 sessions aborted.

Not shown: that the worker owned the connection in the three sessions that
did abort (no journal records it; the one crash file has a cut-off core),
and what kept one thread in END_SESSION for 13 and 290 ms there.

## Existing fixes

None. linuxmint/cinnamon-session up to 6.8.1 and its master, gnome-session,
Debian and Ubuntu (6.6.4-2, 6.8.1-1), Debian's bug tracker and Launchpad
have no report and no commit for this. mate-session-manager uses dbus-glib
and is not comparable. GNOME's GitLab issues were not searched. The fix is
ours.

## Change

One patch, `Handle-the-session-bus-closing-in-the-main-thread-only.patch`:

- The work of the "closed" handler runs in the main context
  (`g_main_context_invoke_full` with a reference on the manager): at once
  when the signal arrives on the main thread, queued for the main loop
  otherwise. It returns when the manager is already disposed.
- `main()` takes the session bus after `require_dbus_session()` and before
  the first GSettings object, and keeps the reference until it returns, so
  the shared connection is the main thread's in every session. Without the
  kept reference the worker makes a new connection of its own.
- One warning, "The session bus was closed in another thread than the main
  one; handling it in the main thread", when the signal still arrives off
  the main thread. After the second point it should never print; it guards
  the order of statements in `main()`.

"closed" is the only callback of the manager that GDBus delivers off the
main thread; proxies, subscriptions, name watching and owning, exported
methods and GSettings "changed" all run on the thread that made them (the
main one), by the code and by test programs.

The path taken when the signal still arrives off the main thread is one
that the new order in `main()` makes unreachable. The verifier's remarks on
it, kept as they are: a call queued after the main loop has ended never
runs and keeps a reference on the manager; `g_object_ref` from the other
thread can race the main thread's last unref; GDBus's exit-on-close follows
in the other thread before the queued call runs; the helper could run
inline in a thread that owns no context while no main loop runs (not
reachable for "closed"). As the owner reads it, none of these is worse than what the unpatched
handler does in that case, which is to do all its work on the other thread.

Unchanged and expected: after the first SIGTERM the manager restores the
default action, and GDBus's exit-on-close ends it with SIGTERM once the
"closed" handlers have returned. "Killed by SIGTERM" or a plain exit of the
session manager at a reboot is the normal end.

## Tests

- Unit test `main-context` (new, in the package build): the helper called
  from a thread with its own context runs the body on the main thread, and
  inline when called on the main thread. It tests the helper, not its
  wiring in csm-manager.c. With the helper replaced by a direct call it
  fails.
- Target: gate/target-test.txt.

What the reboot series can and cannot tell: with an abort rate of 3 in 139,
60 clean reboots would be seen on the unfixed version 27 times in 100, and
were (0 aborts in 60 on +unity13). The series therefore does not count
aborts as its proof. It counts on which thread the handler and `end_phase()`
run, which the fixed version must show as the main thread every time. It
did (21 handler calls, 369 `end_phase()` calls). That alone is weak
evidence: at the rate of the +unity13 series (4 of 26) 21 such calls happen
by chance 3 times in 100, at the rate of the test programs (20 of 420 runs;
the output of 120 of them is kept) 36 times in 100. And because the handler
never arrived off the main thread on +unity14, the queued path and the
warning never ran in the real session manager. That the fix ends the abort
is an inference from the mechanism seen on +unity13, the code, the unit
test and a series in which nothing broke; the abort itself was never
reproduced.

## Publication

- Source: commits d2cd9d0 (the patch), 7ad3d10 (changelog), 1136282 (the
  `Assisted-by` line in the patch header) and 1ea1bae (the changelog entry
  reworded after the verification) on
  Ubuntu-Unity-LifeSupport/cinnamon-session branch a/UNITY-20261222-014, on
  the published +unity13 f7c04b8.
- Build: build/ (chroot snapshot 20261218T000000Z), from 1ea1bae. The
  package was built three times: from 7ad3d10 and from 1136282 (debs
  byte-identical; the reboot series ran on these), and from 1ea1bae, the
  gated build. Against the tested build the gated debs differ in
  changelog.Debian.gz and in the time field of four icon files, which is
  the changelog's date; the session manager's binary is the same file. The
  tested build's manifest and .buildinfo are in build-tested/.
- Repository: database backup
  `~/backups/UNITY-20261222-014-20261224T171905Z` (list sha256
  50365a135f6d31bfc3475eb982290fb27b7eca460dd55bc264beb52f194f1411),
  snapshot `unity-resolute-20261222-014`. Against the live
  `unity-resolute-20261223-020` it adds cinnamon-session +unity14 (source
  and three binary packages: cinnamon-session, cinnamon-session-common and
  the debug package) and removes nothing (gate/snapshot-diff.txt). The
  files in the pool have the sha256 values of the manifest
  (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json).
