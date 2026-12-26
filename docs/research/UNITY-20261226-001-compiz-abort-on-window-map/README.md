# UNITY-20261226-001: compiz ended with an abort and restarted when a window disappeared while it was being shown

Package: compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity4 (on the published +unity3), published
2026-12-26T05:27:52Z; live check: `gate/target-verification.txt`. Found on 2026-12-26 by rows of
UNITY-20261225-008. Test machine: VirtualBox, the fully published stack. Build records: `build/`; gate files:
`gate/`; pictures: `pictures/`; the measuring row with its scripts, tracer, traces and run files: `measure/`; the
design, the Design Challenger's record, the reading of the core and the searches: `records/`. The detailed records
of this task were put into this repository on 2026-12-26 with the project owner's word, after the fix was
published. The scripts in `measure/` are as they ran, with their paths, except that one word was taken out of
their header comments. The core file itself is not here.

## What the user saw

Now and then the whole screen froze for several seconds, then the panel and the launcher disappeared and came
back; a crash dialog for compiz followed. Windows and their programs stayed. On the test machine it happened when
the screenshot program's short-lived window disappeared at the moment compiz was taking it under management, on a
busy machine. From the journal of the two first events: 6 to 7 seconds between compiz's abort and the end of its
process (the display is held all that time), then about 2 seconds more until the desktop is back.

The same crash has been reported for Unity and compiz on Launchpad before, with the stack `XFree` <-
`PrivateWindow::reparent()` <- `PrivateWindow::processMap()`: #758680 (2011), #1217385 and #1225517 (2013),
#1553326 and #1553751 (2016). None has a patch; the last four are marked duplicates of reports that cannot be
read. (Pages read on 2026-12-26.) Upstream's present tree and Ubuntu's newest series have the same code, and
Debian ships another code line, so there is no newer version to take the fix from.

## Cause

When compiz takes a window under management (`PrivateWindow::reparent()` in `src/window.cpp`) it holds the X
server and asks it two questions about the window tree. It did not look whether the questions had been answered.
When the window had just disappeared the first question failed, compiz went on with values nobody had set, and
the C library ended the process. Because compiz held the server at that moment, every program's display stood
still until the process was gone.

In detail (`records/core-reading.md`, `records/design.md`): the abort is glibc's "free(): invalid pointer" from
`XFree (children)` at `src/window.cpp:6982`, right after an unchecked `XQueryTree`; in the core all four outputs
of that call still hold leftover stack contents, and the tracer shows the call returning 0. Why the window can
disappear although compiz holds the server at that moment is read in the X server's source and not traced: a
client that exits is closed down, and its windows destroyed, also under another client's grab.

## The change

Two commits in `src/window.cpp`, 23 lines added and 4 removed, nothing else touched:

- `d9da6ad` "window: use XQueryTree's results in reparent() only when the call succeeded": the values are given a
  defined start, and when either question fails compiz leaves the function the way it already does when the
  window's attributes cannot be read: it releases the server and reports that the window was not taken. Both ways
  out come before anything has been changed for the window.
- `3978659` "window: release the server grab when reparent() meets an override-redirect window": the same function
  had one way out that did not release the server (a window that has become override-redirect in the meantime).
  It releases it there too. This one is read from the code, not seen happening and not exercised by any row.

Nothing changes on the paths where both questions are answered.

What compiz does with such a window afterwards is what it already did when the window disappeared a moment
earlier: it marks it managed, its further requests for the window fail harmlessly, and the destroy notification
that follows removes it. A window that is managed without a frame also exists normally (a window that starts
minimized).

## Measured

The measuring row: 15 key presses, each followed by a picture taken with the screenshot program, with our passive
tracer attached to compiz (`measure/q.bt`: one line for each of the two questions' results, with the window, and
for each entry and return of the function), beside a package build that loads the builder (`measure/row.sh`,
`measure/owed3.py`). The same script, tracer and press count before and after. Run files: `measure/bf-run.txt`
(before), `af-run.txt`, `ag-run.txt` (after), `after-failed-calls.txt`; the journal lines of every abort:
`measure/journal-abort-lines.txt`.

| | Published +unity3 | +unity4 (gated build) |
|---|---|---|
| Runs | 3 | 10 |
| Times the first question failed inside the function | 6 | 6 |
| ... of which compiz ended with an abort | 6 | 0 |
| ... of which compiz went on (same process) | 0 | 6 |
| Abort lines in the journal | 6 | 0 |

- On +unity3 every failed question was followed by an abort (6 of 6), two per run; compiz's process changed each
  time. The per-run figure of the before includes the aftermath of each abort (the restarted compiz takes every
  open window through the function again) and is not compared with the after's.
- On +unity4 the six failed questions fell into four of the ten runs; three came beside the load build and three
  in runs after it had ended. Each time the function returned at once (0.7 to 5.4 ms later, same process). The next
  time it was entered it ran through with both questions answered in three cases; in the other three the next
  entry returned early without reaching the questions (the trace does not say by which way out), as about half of
  all entries do in every run, and a later entry in the same run ran through. The server had been released each time. compiz's process was the same from the first run to the last.
- In the live check on the published build, beside a load build (`measure/lv-run.txt`): 2 more runs, 3 failed
  questions, 3 survived, 0 aborts, one compiz process. With them: 9 survived of 9 on +unity4.
- After each of the ten runs: another program got its answer from the X server in 0.02 to 0.04 s (the server is
  not held); the active window was the live settings window; the window list had no window of the screenshot
  program; the launcher had its four icons and no extra one (pictures looked at); a Super tap opened the Dash and
  typed text arrived in it; bamfdaemon, the panel service and the settings daemon were the same processes.
- Without the tracer the published +unity3 did not abort in any of our rows: 200 pictures with the screenshot
  program and 200 presses of the PrintScreen key on a quiet builder, and the same beside a load build: 0 aborts in
  800. The tracer adds delay inside the function, between the reading of the window's attributes and the first
  question, which is where the window can disappear, so it makes the event more likely;
  that is why the measuring row has it, and why a user will meet the abort far less often than the row does.

## Other rows on +unity4 (ordinary programs, no tracer)

The same scripts were run on +unity4 and, after the way back, on the published +unity3 (`raw/regress-*.txt`,
`raw/regress2-*.txt`, picture sheets `pictures/regress-unity4-1.png`, `-2.png`; scripts `measure/regress.py`,
`regress2.py`, `regress3.py`).

- Windows opened and closed: xterm, the terminal, a file manager window, a dialog; Writer opened, restored,
  minimized, brought back with Alt+Tab, maximised; a fullscreen terminal with a dialog mapped over it; a terminal
  started minimized; ten message windows that close themselves after one second; a notification bubble; then
  compiz restarted with these open and everything closed. 26 steps: the active window is the same in every step on
  both builds; in ten steps the window lists differ by one entry without a title, which we take to be the
  screenshot program's own short-lived window caught or not caught in the list (the records show only the empty
  title). compiz's process changed only at the restart the row makes. 0 aborts on both.
- A shaded window (compiz's own key, Control+Alt+S as bound) and a window started minimized, then compiz
  restarted: both keep their state; a command typed into a new terminal afterwards ran. Two workspaces for the row
  (the setting put back afterwards): a window moved to the other workspace and back with the standard keys. An
  editor's Replace dialog closed and opened again: the same window mapped twice. The records of both builds say
  the same once window ids, process ids, the settings window's title (it depends on the language of the reading
  shell) and the screenshot program's short-lived entry (caught 3 times on +unity4, 6 times on +unity3) are set
  aside.
- Popup windows mapped right after their creation, read with xwininfo while they are up (`raw/regress3-re-unity3.txt`):
  the notification bubble and an editor's context menu (Shift+F10) are override-redirect windows, on +unity3 and, in the live check, on the published +unity4
  (`raw/regress3-rf-live-unity4.txt`, `pictures/live-bubble.png`, `live-context-menu.png`).
- Pictures without a tracer on +unity4 (`raw/plain-loops.txt`): 200 with the screenshot program and 200 presses of
  the PrintScreen key on a quiet builder, and the same beside a load build: 800 pictures, 0 aborts, one compiz
  process throughout. (The same four loops on +unity3: 0 aborts as well; see above.) "Quiet" and "beside a load
  build" are not exact at the edges: the quiet PrintScreen loop on +unity4 overlapped the start of a build, and the
  loaded one ran its last minutes after its build had ended. Three more loops on +unity3 that ran mostly or partly
  without the intended load are not counted: 200 and 200 pictures and 198 of 200, 0 aborts in all three.
- Lock with Super+L and lock by idleness, once each on +unity4: locks, unlocks with the password, stays unlocked.
- smoke before the installation, after it and after all rows: equal (`raw/smoke-*.txt`). Installation from the
  gated build's files with hashes equal on both sides, nothing removed (`raw/install-after.txt`,
  `raw/debs-sha256-*.txt`; apt upgraded exactly the six installed compiz packages; of the stack comparison on the
  test build only the last lines were kept, which show two of them); 0 of
  59 after the way back to +unity3 from the repository (`raw/way-back.txt`).

## Run and owed

Against the test rows of the approved design and the Design Challenger's conditions (`records/design.md`,
`records/design-challenger.md`; the numbers are theirs).

| Row | State |
|---|---|
| 1. Before: the measuring row on +unity3 until 5 aborts | run: 6 aborts in 3 runs, with the final tracer |
| 2. After: the same row; failed questions seen and survived | run: 10 runs, 6 failed, 6 survived, 0 aborts |
| 3. After a survived failure the window is gone and the desktop whole | run, after each of the 10 runs (not at the moment of each failure) |
| 4. Pictures without the tracer, quiet and beside a load, before and after | run: 4 x 200 before, 4 x 200 after, 0 aborts |
| 5. Ordinary window life, before and after | run. Not run: tooltips; Calc; opening the settings window (it was open throughout); a window on a second monitor |
| 6. Session start and compiz restart with windows open | run (restart with open, minimized and shaded windows; two logins in all, one per installed build) |
| 7. Lock and unlock, Super+L and by idleness | run on +unity4, once each |
| 8. smoke, stack comparison, the package build's own tests | run; 1439 tests in the build |
| 9. Unit test | none possible without moving code; not done |
| C1. Tracer as the Design Challenger asked, the same script before and after, a fresh before | done |
| C2. Text corrections of the design | done |
| C3. Named as read, not run: the second question's failure, the lack-of-memory cases, the override-redirect way out | named in "Limits" |
| C4. After each survived failure: active window live and keys arrive, the server not held, no leftover icon | run per run; plus the Dash, bamfdaemon and the panel service. The typed text went into the Dash, not into the active window; a command typed into the active terminal after runs with survived failures: in the live check on the published build (3 survived failures in 2 runs, the command ran both times) |
| C5. A window that withdraws and maps itself again; an override-redirect window mapped right after creation; compiz restart with a minimized and a shaded window; the picture loop under load without the tracer | run; the override-redirect popups on +unity3 and, in the live check, on +unity4 |
| C6. Stack comparison, clock and idle lock before each series | done before the first series and around the installations; the readings before the first series were not kept as files |
| C7. The branch starts from the source of the published +unity3 | done (`4d7ead5`) |

Of three things that were not read in the code, the rows showed: bamfdaemon - shown (same process, no leftover
icon); whether the toolkit replaces compiz's X error handler - shown indirectly only (the failing requests on the
dead window did not end compiz in 6 of 6); other compiz plugins with a window that has no frame - shown only for
the plugins of the Unity profile in these sessions, by survival, not read.

## Limits

- The second commit (the server released on the override-redirect way out) and the failure of the second question
  (about the root window) are read from the code; no ordinary program makes them happen, so neither was run.
- If the X library itself cannot answer for lack of memory while the window is still alive, the window stays
  managed without a frame until it is mapped again; from two of the function's four callers nothing maps it again.
  Before the change the same situation used values nobody had set. Read, not run.
- Measured in a virtual machine; no real hardware.
- No unit test: the function calls the X library directly and compiz's unit tests have no stand-in for those
  calls; the integration tests that run against a real X server are not built in the package build.

## The build

Built from `b7ad8f8` (the two commits and the changelog on `4d7ead5`, the source of the published +unity3), on
2026-12-26. 24 binary packages, all names already published. The package build runs 1439 unit tests. The first
gated build failed on one of them, `CompTimerTestCallback.TimerOrder`, a wall-clock test of the timer library
that the change does not touch; the second, same source, passed all 1439 and is the gated build. That test failed
three times in six builds made that night, once on this source and twice on the unchanged +unity3 source, each
time while one of our rows was pressing keys on the test machine (a picture loop twice, the measuring row once);
it passed three times, once with the measuring row running and twice with the test machine quiet or nearly so
(the build logs carry no time per line, so the overlap is known to a minute or two only).

Database backup before the repository steps: `~/backups/UNITY-20261226-001-20261226T052159Z`, list sha256
`d10b44ea8c9eeb3c42e9be870f91ed9f82990d8d4e9f6b3773f3026a6e387262`. Snapshot `unity-resolute-20261226-001` on the
live `unity-resolute-20261225-008`: 25 records added, nothing removed or changed (`gate/snapshot-diff.txt`,
`gate/pool-check.txt`).

## Seen by the way (not changed here)

- Other unchecked X library calls in compiz noticed while reading for this task: `records/other-unchecked-calls.md`
  (read, not run; none fixed here except the two marked there). The findings in Unity's plugin are
  UNITY-20261226-002's.
- With the PrintScreen key pressed every 1.5 s on a loaded machine, 2 of 200 presses made no picture (one of the
  three uncounted loops above): the
  screenshot program was still running from the press before and its second instance refused to start (two lines
  in the session journal). Not compiz.
