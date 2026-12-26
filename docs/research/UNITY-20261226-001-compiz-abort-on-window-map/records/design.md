# UNITY-20261226-001: compiz ends with an abort while a window is being shown - design

Public copy of the design the fix was made from, put into the repository on 2026-12-26 after the fix was published.
Notes about who decided what are left out; one list of places outside this fix is replaced by a pointer.

Package: compiz
1:0.9.14.2+25.10.20250930-0ubuntu3+unity3 (published); proposed +unity4.

## The defect, as measured

- Twice on target on 2026-12-26 (01:26:24Z on the published stack with unity +unity28; 01:31:03Z on the unity +unity29
  test build): journal "compiz: free(): invalid pointer", unity7.service code=dumped status=6/ABRT. Both in the row
  owed3.py: bpftrace uprobes in compiz, a picture with gnome-screenshot every few seconds, a full-load build on the
  builder beside it. 2 aborts in 2 runs of about 30 pictures each.
- Without the tracer, quiet builder: gnome-screenshot -f 200 times: 0; the PrintScreen key 200 times: 0; more than a
  thousand helper pictures in two days before: 0. About 40 traced runs without a full-load build beside them: 0.
- What the user gets when it hits (from the journal's timestamps of the two events, not watched): the abort happens
  while compiz holds the server grab, and the process stays until the core is written: 6 to 7 s with the whole display frozen for every program, then about 2 s without panel,
  launcher and key bindings while unity7 and unity-session.target restart. Windows survive. A crash dialog appears.

## Cause

READ FROM THE CORE (second event; compiz-core-dbgsym +unity3; records core-reading.md, core-reading-gdb.txt):

- SIGABRT from glibc's free() via XFree, called at src/window.cpp:6982 in PrivateWindow::reparent(): the
  `XFree (children)` in the `if (parent_return != root_return)` branch right after
  `XQueryTree (dpy, id, &root_return, &parent_return, &children, &nchildren)` (6978). Caller processMap() (5619),
  from the MapRequest handler (event.cpp:2100). Main thread.
- The window: gnome-screenshot's, 1280x800 at 0,0, not override-redirect, unmapped, not yet managed, no frame. Its
  attributes had been fetched successfully at 6963.
- All four outputs of XQueryTree hold leftover stack contents (children: an address in libxcb's code; nchildren
  0x7ffe; root_return equal to the local dpy; parent_return a heap address). None was written.

CONCLUDED: XQueryTree failed and left its outputs untouched (libX11 1.8.13 does leave them untouched on a failed
reply, by disassembly); compiz compared two unset values and freed an unset pointer.

READING, NOT TRACED - why the call can fail under the grab: reparent() takes the server grab at 6957 and the
attribute query at 6963 is a real round trip, so the window existed under the grab. In xorg-server 21.1.22
(os/io.c:665-672, dix/dispatch.c:281-312, os/connection.c:1083-1099; none of our +unity3 patches touches these
files, checked in branch a/UNITY-20261224-006 at cd659f3) a grab only mutes the server's READ interest in the other
clients (os/connection.c:1103-1113); their sockets stay watched, and a hang-up or error on one is turned into
X_NOTIFY_ERROR (os/ospoll.c:638-655), on which ClientReady calls CloseDownClient at once with no grab check
(os/connection.c:597-602). So a client that simply exits is closed down, and its windows destroyed, under another
client's grab (the Design Challenger's reading, checked). A second route: AbortClient() after a failed write marks the
client ready regardless of the grab (os/io.c:665-672). gnome-screenshot -f ends within half a second of its start. THE FIX DOES NOT LEAN ON THIS: an Xlib call may fail
for any reason, and its outputs may be used only when it succeeded.

## Is it known, is it fixed (existing-fix gate)

- Not fixed anywhere found: upstream's 0.9 tree head ff7ff00fb3c4 (2025-09-30) has the same lines (src/window.cpp
  identical to Ubuntu's 0ubuntu3); Ubuntu's newest series carry 0ubuntu3; Debian ships only the 0.8 line, a
  different code base without this code; no distribution patch on this spot (Arch's five, Fedora's four looked at).
  So there is no newer version to carry: a patch is the only way. (search.md; a delegated search.)
- Reported by users, pages reread 2026-12-26: LP #758680 (2011, "compiz crashed with SIGSEGV in free()", stack free
  <- XFree <- PrivateWindow::reparent() <- processMap(), marked duplicate of #758307, which was fixed in 2011 for a
  stack without reparent()); LP #1217385 and #1225517 (2013, abort "munmap_chunk(): invalid pointer", XFree <-
  reparent() <- processMap(), New, duplicates of #1138215, not readable); LP #1553326 and #1553751 (2016, SIGSEGV in
  free, XFree <- (compiz core) <- processMap(), New, duplicates of #1551866, not readable). No patch or branch on any.

## Proposal: use XQueryTree's outputs only when it succeeded

In PrivateWindow::reparent() only:

1. Initialise the locals: `nchildren = 0`, `children = NULL`, `root_return = None`, `parent_return = None`.
2. First call (the client): if XQueryTree fails, leave exactly as the function already leaves when the attribute
   query fails four lines above: XUngrabServer, XSync, return false. If it succeeds, as today (the "already
   reparented" exit frees the list, ungrabs and returns false; otherwise the list is freed).
3. Second call (the root, 6991): `children` is reset to NULL and `nchildren` to 0 after the first list is freed. If
   the call fails: XUngrabServer, XSync, return false. It sits before XChangeSaveSet and before any window is
   created, so this exit also changes nothing. (Today a failure there, if the client window had children of its
   own, reads a freed list at 7074-7096 and frees it a second time at 7099.) The root cannot be a bad window, so
   this exit is reachable only through an allocation failure in Xlib: it is read, and cannot be run.

About ten changed lines, no new state, no change to any path on which the calls succeed.

### The state each failing exit leaves

Both new exits are before the first request that changes anything (XChangeSaveSet at 6993): no frame, no wrapper,
serverFrame still None, save set untouched, root event mask untouched, grab released. That is the same state as the
two exits the function has today (attribute query failed; window already reparented by someone else).

What the callers then do: all four (processMap 5619, the constructor 6281 and 6335, MapNotify with pendingMaps at
event.cpp:1526) ignore the return value today and go on: `managed = true`, placement, and in processMap the map
itself. For a window that is gone those requests end as X errors, which compiz's error handler takes, and the
DestroyNotify that follows removes the window object. This is not a new state: it is what happens today when the
window dies a moment earlier (the attribute query fails), and a managed window without a frame also exists
normally (a window that starts minimized is managed with no frame, processMap 5616-5621). To be shown by the rows,
not only read: after a failed XQueryTree the window object is gone after its DestroyNotify (window count back).

If XQueryTree failed for a window that is NOT gone (only an allocation failure can do that): from processMap the
window's own MapNotify retries reparent() (show() raises pendingMaps, window.cpp:4744; event.cpp:1518-1526). One
state today's exits cannot produce, named by the Challenger: from the constructor paths (6281, 6335) or from that
MapNotify caller itself, a window alive, viewable and managed without a frame, with nothing left to retry. It needs
an allocation failure inside Xlib at that moment; before the change the same failure frees or reads unset memory.
Not a blocker; said in the card's limits as read, not run.

### The override-redirect return without an ungrab

`if (wa.override_redirect) return false;` at 6971 returns with the server grab held. Reachable by reading: the
MapRequest handler refreshes the flag (event.cpp:2092) and calls processMap() whatever it is, so a client that sets
override-redirect between its map request and compiz's handling reaches it. The grab then lasts until compiz's next
XUngrabServer anywhere (grabs do not nest): the next reparent() or a ServerLock going out of scope. Not observed,
not measured. PROPOSED: its own backlog line, not in this patch, unless the Challenger sees a reason to take the
one-line ungrab along (it would make the rule "every exit of reparent() releases the grab" complete).

### What it does not solve (named)

- Other places in compiz that were noticed while reading for this task: other-unchecked-calls.md. The findings in
  Unity's plugin: UNITY-20261226-002.
- The server side (a client closed down under another client's grab) is not touched.
- unreparent() (7217) has the same unchecked call but initialises children and frees nothing unset.

## Alternatives weighed

- Check through the existing seam (SyncServerWindow / ConfigureRequestBuffer has queryAttributes but no tree query):
  adding a queryTree method there would make a unit test possible but moves code and widens the patch; not for a
  carried fix.
- Wrap the block in compiz's error checking (CompScreen::checkForError): does not help, the failure is already
  reported by the return value, which is simply not read.
- Do nothing in compiz and fix the server: the server behaviour is old and may be intended; compiz must not free
  unset pointers whatever the server does.

## Tests (before and after; target; passive tracing, ordinary programs only)

No client is written to make compiz fall; nothing is stopped or frozen. A row in which compiz restarted is void for
any other purpose.

1. Before (published +unity3): the row that gave 2 of 2 - owed3 as it was (count.bt, a picture every few seconds)
   beside a real full-load build on the builder - repeated until 5 aborts or 15 runs; count per run and per picture.
   The tracer gets one more line for both before and after: the return value of XQueryTree in compiz (uretprobe on
   libX11, comm compiz) and the entry of reparent(), so that a failed call is seen whether or not it kills.
2. After (+unity4 test build, hashes compared): the same row, at least three times the runs the before needed per
   abort: 0 aborts; AND the trace must show at least one XQueryTree that failed inside reparent() with compiz going
   on (pid unchanged). If no failed call is seen in the after runs, the after proves nothing and is said so.
3. After a failed call in the after runs: the window is gone from compiz's list after its DestroyNotify (the
   launcher shows no leftover icon; xprop -root _NET_CLIENT_LIST has no such id), and the next pictures work.
4. Without the tracer, before and after: gnome-screenshot -f 200 times and the PrintScreen key 200 times, quiet (the
   before is done: 0 and 0) and beside the load.
5. Ordinary window life after the change: the 33 lens rows are not about windows; instead: start and close Writer,
   Calc, the settings, a terminal, a file manager window, a dialog, a menu, a tooltip, a notification bubble; a
   window that starts minimized; minimize and restore; maximise; move between workspaces; Alt+Tab; a window mapped
   while another is fullscreen. Pictures before and after, same script.
6. Session start and compiz restart (systemctl --user restart unity7.service) with windows open: all windows get
   frames again (reparent() runs for every existing window from the constructor path).
7. Lock and unlock (Super+L and by idleness) once each: unchanged.
8. smoke.sh before and after; stackcmp; the compiz build's own tests as the package build runs them (said from the
   build log whether it runs any).
9. Unit test: reparent() calls Xlib directly; SyncServerWindow has three methods and no tree query
   (syncserverwindow.h:40-44), the tests mock only those and nothing in src/tests links window.cpp. The xorg-gtest
   integration tests are not built on amd64 because libxorg-gtest-dev is commented out in debian/control:42 and
   CMakeLists.txt:209 falls back. No unit test without moving code; the proof is rows 1 to 3.

## Release

compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity4. New binary names against last-live: none expected (same source
package, same control file); checked against the build manifest before the gate. Routine publication (not lock or
login, no new package).


## After the Design Challenger's round (APPROVE WITH CONDITIONS, design-challenger.md) - all conditions taken

- C1, the probe: a per-thread flag set at reparent() entry and cleared at its return; the window id saved at
  XQueryTree entry; one line per XQueryTree return with return value, window id and the flag; one line per
  reparent() return with its value. The same script before and after; the before is taken fresh with it (the 2 of 2
  seen was with another probe set). The entry probe on XQueryTree adds delay between the attribute reply and the tree
  request, so it widens the race: said in the card. The after counts SURVIVED FAILED CALLS inside reparent() with
  compiz's pid unchanged, at least 5, not runs. The filter by process name still traps every process that calls
  XQueryTree (harmless, said).
- C2: the server paragraph, the "today" sentence, the "not gone" paragraph and the unit-test reason are corrected
  above. libX11 on target and builder is the same build (2:1.8.13-1ubuntu0.1, same file hash).
- C3: the report and the card list as READ, NOT RUN: the second exit, the allocation-failure cases, and the
  override-redirect hunk if it is taken.
- C4: row 3 also checks after each survived failure: _NET_ACTIVE_WINDOW names a live window and a typed key reaches
  it; another client answers at once (no grab left: xprop -root returns within a second); the launcher shows no icon
  for the gone window.
- C5, regression rows added: a window that withdraws and maps itself again (an ordinary program doing so, e.g. a
  dialog closed and reopened, a terminal hidden and shown by its own menu - chosen from installed programs, not
  written); an override-redirect window mapped right after creation (menus and tooltips of ordinary programs);
  compiz restart with one minimized and one shaded window; the picture loop under load without the tracer, before
  and after.
- C6: before each series: stackcmp, target's clock, and the idle lock held off (idle-delay 0, test value) with VT and
  lock state read around the series.
- C7: the task branch starts from 4d7ead5, the source commit of the published +unity3 (origin unity/resolute; checked
  against the publish record before the first commit).
- The override-redirect return: the Challenger recommends taking the ungrab along as its own hunk (same shape as the
  two new exits, same symptom class - a frozen display; it showed that nothing in the same handler releases the grab
  and that frozen clients cannot send the request that would end it). Taken into the release as its own commit.

The change as it would read (prototype text only, nowhere in a branch):

    unsigned int nchildren = 0;
    Window       *children = NULL, root_return = None, parent_return = None;
    ...
    if (wa.override_redirect)
    { XUngrabServer (dpy); XSync (dpy, false); return false; }
    if (!XQueryTree (dpy, id, &root_return, &parent_return, &children, &nchildren))
    { XUngrabServer (dpy); XSync (dpy, false); return false; }
    ... (the "already reparented" exit as today) ...
    XFree (children); children = NULL; nchildren = 0;
    if (!XQueryTree (dpy, root_return, &root_return, &parent_return, &children, &nchildren))
    { XUngrabServer (dpy); XSync (dpy, false); return false; }

## Unity's plugin and a managed window without a frame (a delegated reading, 2026-12-26)

Tree read: unity 30e6645e (+unity27; +unity28 and +unity29 changed only key handling in unityshell.cpp and
UnityshellPrivate, not the files concerned). Reading only. Result: Unity copes with a managed window whose frame()
is 0; no crash, bad free or stale pointer on the path the new exits create.
- Guarded: Unity's own frame window is made only when the compiz frame is non-zero (decorations/DecoratedWindow.cpp:259,
  240, 262); no frame means only a shadow (CompizUtils.cpp:222); windowNotify's BeforeDestroy/Unreparent call
  Undecorate(), safe without a frame; ~UnityWindow clears its references; XWindowManager, PluginAdapter and the
  launcher's tracking check results or go by window id; the lock screen code handles frame 0.
- Requests on a dead window or frame 0 end as X errors taken by compiz's handler.
- Findings outside this fix's path: UNITY-20261226-002.
- Not checked: whether GDK replaces compiz's X error handler at gtk_init_check (unityshell.cpp:5194); bamfdaemon; the
  other compiz plugins with frame 0. The rows have to show these.
