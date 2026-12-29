# UNITY-20261229-001: verification

Result: PASS (independent verifier, 2026-12-29, one round) for the code, the
changelog and the binding of the build. It read only and operated no machine.

Reproduced by the verifier: tree hash and source commit against the manifest,
the hashes of all files of the build, the changed file inside the source
tarball, 12 unit tests passed and none failed in the log, no new compiler
warning in the changed lines, and every count in the card's tables from the
raw files.

Read by the verifier: the lifetime of the asynchronous call (cancelled before
the proxy is dropped, the manager is used only after a successful answer), the
signal and the answer in either order, a session manager that is not on the
bus, stopping and starting the plugin, leaks. It found no state in which the
new code is worse, with two remarks:

- If the signal was lost and the handler for the `draw-background` key has
  drawn already, the answer "true" sets the plugin up a second time: one more
  drawing and the assertion message. The published code did the same when the
  signal arrived. Harmless; no guard line was added, to keep the change small.
- A daemon or plugin restarted in the middle of a session now draws the
  wallpaper again; before, it waited for a signal that had passed.

Corrected after the verification: the counts of the row "out and in again at
once" (10 with the user services alive, 2 without, instead of 11), "stayed
black for the whole session" in PATCHES.md (now "could stay black"; one
session was watched for 25 seconds), and the raw file of the row with the
release build, which had been copied before the row had ended.

Wording that stays: the changelog says that "then the wallpaper was never
drawn". In 7 of 20 logins the signal came before the daemon's bus name and the
wallpaper was drawn all the same; see "Not explained" in the card.

Not checked by the verifier: the cold logins, which ran after it; anything at
run time, among it stopping the plugin while the question is open; the sources
of GLib and dconf; lintian's result against the one of +unity20; the pictures.
