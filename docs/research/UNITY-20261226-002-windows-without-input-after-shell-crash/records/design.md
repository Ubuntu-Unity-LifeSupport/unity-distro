# UNITY-20261226-002: windows left without input after the shell ends abruptly - design

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity30 (published); proposed +unity31. Files: plugins/unityshell/src/
inputremover.cpp, unityshell.cpp. The code is Ubuntu's, unchanged by us (since lp:unity r3161, 2013).

## The defect, as measured (target, published stack, 2026-12-26)

Unity does not unmap a minimized window: it keeps it mapped, marks it hidden and takes its input shape away, so that
the switcher can show live previews (option show_minimized_windows, default on). "Show desktop" does the same to every
window. The saved input shape is kept in memory and, for recovery, in the property _UNITY_SAVED_WINDOW_SHAPE on the
window.

- Ordinary use: minimize and bring back 20 of 20, show desktop and back 10 of 10, orderly restart of the shell while
  minimized 6 of 6: every window comes back with its whole input shape, the property gone (rows/shape-s1.txt).
- The shell ended abruptly (kill -KILL of the session's compiz, allowed for this test by the project owner; systemd
  restarts unity7 in about 1 s; rows/kill-k1.txt, 5 runs per row, passive reads and a picture after each):
  - control (a terminal open): 5 of 5 unchanged and usable;
  - S, the desktop was shown: 0 of 5 usable. Every window is drawn and looks normal, has an EMPTY input shape (no
    pointer event can reach it; read, no pointer device used), is marked hidden, does not get the keyboard, keeps the
    property. Show desktop twice, Alt+Tab, minimize and restore: no change, 5 of 5. No repair found short of
    logging out.
  - M, a window was minimized: 0 of 5 usable. The window is unmapped, input EMPTY, property present; Alt+Tab did not
    bring it back (5 of 5). The launcher shortcut of its icon brings it back only at the SECOND activation (one run).
- Only unity7 ended in these rows (19 kills; journal).

## Cause (traced: trace-summary.md; then read)

Three faults on the recovery path:

1. The property can never be read back. WindowInputRemover::queryProperty() (inputremover.cpp:379-482) tests
   `if (!XGetWindowProperty (...)) return false;` at :399 - Success is 0, so a successful read returns false at once
   (and leaks the three longs read). The trace shows "queryProperty returned 0" at every call. The rest of the function
   has never run: the second read (:438) has the same inverted test, its length is computed from *nInput before
   anything set it (:432), and the rectangles are filled with `(*input[i]).width` (:476-477), a precedence slip that
   writes outside the array for i > 0.
2. For a window that was NOT minimized (branch S) nothing in the new shell looks at the property. The only reader is
   the remover's constructor, and a remover is constructed only when a window is minimized or the desktop is shown
   (UnityWindow::GetInputRemover, unityshell.cpp:1410). The trace of branch S has no remover call at all in the new
   shell.
3. For a minimized window (branch M) UnityWindow's constructor does find the property
   (WindowHasInconsistentShapeRects, unityshell.cpp:4729-4782) and replays "unminimize, minimize" - the only thing
   that branch does. The replay makes a new Unity minimize handler with a new remover, which (fault 1) saves the
   current, empty shape. Meanwhile core has unmapped the window (its WM_STATE is Iconic), and on that unmap notify
   Unity switches its own minimize wrappers off for a window with mapNum 0 (unityshell.cpp:3561-3583). The first
   activation therefore runs core's unminimize alone (traced: CompWindow::unminimize without UnityWindow::unminimize):
   the window is mapped while Unity's handler still holds its input removed. The map switches the wrappers on again
   and the second activation reaches Unity's handler, which restores the shape and deletes the property.

## Is it known, is it fixed (existing-fix gate)

KNOWN_NOT_FIXED (search.md, lp-reread.md): the file is the same in upstream's ubuntu/devel head 6f01ccb7 (2026-04-21)
and in Ubuntu's newest series (7.7.1+26.04.20260306-0ubuntu3 everywhere); no Debian package; no distribution patch
found. The code came in 2013 as the fix of LP #851964 "Can't access minimized window after Unity restarts" (minimize,
unity --replace, try to switch to it: "You can't"), with both inverted tests already in the merge; a comment of
2013-03-02 on that bug says it still does not work. LP #986260 (compiz Confirmed/High, 2012, no patch) and LP #932189
/ #976302 describe the same family. Nobody names the cause. There is no newer version to carry.

## What the user should have (decided here, before the code)

- S: when the new shell has started, every window is usable at once: whole (or its own saved) input shape, the
  hidden mark that show desktop left is cleared, the property is gone. The new shell does NOT come up in "desktop
  shown" mode. Reason: the new shell has lost show desktop's state anyway (its fade handlers and its list of windows
  are gone), a crash dialog is on the screen, and windows that are drawn but marked hidden are exactly the trap we
  measured; "all windows back" is the state an orderly restart leaves (6 of 6) and the least surprising one.
- M: the window stays minimized, and its FIRST activation (launcher, Alt+Tab) brings it back usable. It is left
  minimized the way compiz core minimizes (unmapped, WM_STATE Iconic), not the way Unity does (mapped, input removed):
  core has already unmapped it at that point, and the first un-minimize goes through core. The cost: until that
  window has been brought back once it has no live preview in the switcher - the same as a window that starts
  minimized today.
- A window whose saved shape cannot be trusted (see below): the whole window is made clickable.
- Nothing changes when no window carries the property, i.e. in every start that does not follow an abrupt end.

## Proposal

One place for the recovery: UnityWindow's constructor, in the branch that already tests for the property.

1. inputremover.cpp, queryProperty() made correct as a whole:
   - the result tests (`!= Success`), both;
   - the first read's data freed on every path; the second read's length taken from the header just read
     (3 + 4 * count), with a sane upper bound on the count;
   - `(*input)[i]` for all four members;
   - on any mismatch (type, format, version, length) return false with nothing allocated.
2. inputremover.cpp, the constructor: today it restores only when queryProperty() succeeds. Add: when the property
   EXISTS on the window but cannot be used (queryProperty false although the property is there, or the window's size
   check fails), reset the input shape to the default (XShapeCombineMask None = the whole window) - the safe default.
   In both cases the property is deleted (today only the destructor deletes it).
   A window without the property is untouched, as today.
3. unityshell.cpp, UnityWindow's constructor, the `WindowHasInconsistentShapeRects` branch: replace the "unminimize,
   minimize" replay by the recovery:
   - construct a remover for the window and release it at once (its constructor restores or resets the input shape,
     point 2; nothing else is removed);
   - if core does not count the window as minimized, clear the hidden mark (`changeState (state & ~Hidden)`) - branch S;
   - if core counts it as minimized, leave it to core: no Unity minimize handler is made for it - branch M. Unity's
     wrappers follow the existing rule (off while the window is unmapped, on again at its map,
     unityshell.cpp:3561-3583), so its first activation un-minimizes through core and the window is a normal one from
     then on.
4. A second commit, riding along: sendShapeNotify()'s second XQueryTree (:244-259) checked, and its list freed (a
   leak of one list at every un-minimize and every return from show desktop today).

Not touched: the normal path (save, remove, restore from memory, the destructor); the minimize handler; show
desktop's handler; compiz. No new setting, no new state kept anywhere.

### What it costs, what it does not solve (named)

- More than one function: about 60 lines in two files. The constructor branch changes behaviour only for windows that
  carry the property at the start of a shell.
- After a crash a minimized window is core-minimized until first brought back (no live preview until then).
- "Desktop shown" is not restored after a crash; all windows come back.
- A window with an input shape of its own gets that shape back only if it was saved with rectangles; none of the
  installed ordinary programs looked at has one (terminal, editor, settings, a GTK dialog, xeyes, oclock, the
  on-screen keyboard), so that path is covered by the unit test only.
- The orderly restart un-minimizing windows that were minimized by the key (seen 6 of 6) is not changed here.
- Shapes are restored from what the old shell saved; if the window changed its own input shape while it was hidden,
  the saved one wins (as on the normal path today).

## Alternatives weighed

- Only correct queryProperty(): fixes neither branch (the trace: S never constructs a remover; M's replay still ends
  with the handler and core out of step).
- Keep the replay and repair it (make Unity's handler and core agree for a window that core has unmapped): more code
  in the most fragile part (the wrappers switched on and off by map state), for the live preview of a window after a
  crash only.
- Keep "desktop shown" after a crash (re-enter show desktop mode for the windows that carry the hidden mark): needs
  the show desktop handlers rebuilt from window state; more state to get wrong, for a state the user did not ask to
  keep.
- Reset every window's input shape at start without reading the property: loses a window's own input shape always;
  the property exists for exactly that.
- Fix it in compiz core: core does not know Unity's property.

## Tests (before and after; target; passive reads; the kill as allowed for this task)

1. S, M and control rows with the kill, 5 runs each, same script (killrows.py): before as measured (C 5 of 5, S 0 of
   5, M 0 of 5); after: S 5 of 5 usable at once (input whole, not marked hidden, property gone, a typed command runs
   after Alt+Tab to the window); M 5 of 5: still minimized after the new shell starts, property gone, and usable after
   the FIRST Alt+Tab and, in a second row, after the FIRST launcher shortcut; control unchanged.
2. The trace of S and M again on the new build: the remover's constructor restores at the start of the new shell
   (queryProperty returned 1, XShapeCombineMask or Rectangles, XDeleteProperty), no minimize handler made for M.
3. The shell dies twice in a row (kill, wait for the new shell, kill again) in S and in M: windows as after one.
4. Ordinary use again, the 36 cycles (minimize 20, show desktop 10, orderly restart 6): unchanged.
5. Switcher and spread with a minimized window before any crash (live preview still there); after a crash and the
   first bring-back, minimize it again: live preview back.
6. A window minimized, the desktop shown, then the kill (both at once).
7. Unit test (new, tests/test-input-remover/ has only a hand-driven program today): under a dummy X server, a window
   with (a) the property saying "no shape" and an empty input shape, (b) the property with two rectangles, (c) a
   property of the wrong version, (d) a property cut short, (e) no property: a remover is constructed and destroyed;
   expected: (a) whole window, (b) exactly the two rectangles, (c) and (d) whole window, (e) untouched; property gone
   in (a)-(d). (a)-(d) fail on today's code. Built and run in a unit chroot (the package build runs no unit tests).
8. The leak commit: compiz's memory over 200 minimize and bring-back cycles, before and after, six readings.
9. smoke.sh before and after; stackcmp; lock and unlock once (unchanged).

## Release

unity 7.7.1+26.04.20260306-0ubuntu3+unity31; new binary names against last-live: none expected (checked against the
manifest). Routine publication (not lock or login, no new package). Worth offering upstream (LP #851964, #986260):
yes, by its nature - a line for the project owner, no packet in this task.

## After the Design Challenger's round (APPROVE WITH CONDITIONS, dc-round1.md) - all conditions taken

- C1, branch M RE-DECIDED: the recovery UN-MINIMIZES the window. The earlier "leave it core-minimized, first Alt+Tab
  brings it back" was wrong: the switcher lists only mapped windows, and the rows already showed a core-minimized window
  staying unmapped after Alt+Tab (kill-k1, M runs 1-5). What the user gets after a crash is then the same in both
  branches and the same as after an orderly restart (6 of 6 un-minimized): every window back on the screen, usable,
  reachable by Alt+Tab and by the launcher. Cost, said plainly: windows the user had minimized are on the screen again
  after a crash. Before code for M is settled, one traced prototype run (scratch build, not a branch): core's
  unminimize called from UnityWindow's constructor while the window's unmap by core is pending - that it ends mapped,
  with core's minimized false and WM_STATE Normal.
- C2: the recovery uses a bare temporary `compiz::WindowInputRemover (dpy, id, id)`, not GetInputRemover() (whose lock
  saves and removes again). In the remover's constructor mShapeMask is read with XShapeInputSelected() before the restore,
  so that core's own ShapeNotify selection on the window is kept. The restore from the property passes Unsorted. The
  property is read once; it is used only if nothing is left unread and its length is exactly 3 + 4 * count, count capped
  at 32768; anything else is "unusable" and gives the whole window.
- C3, rows added: orderly restart with the desktop shown, before and after (the Challenger expects it broken today in
  the same way: Hidden left, no property - if the before row shows that, the Hidden mark is cleared for every window
  that is viewable, not minimized by core, not shaded and marked Hidden at the start of a shell, with or without the
  property, and the design's "nothing changes without the property" becomes "nothing changes for a window that is not
  left marked hidden"; C is told before that is coded); `compiz --replace` in S and M; a transient dialog minimized with
  its parent, then the kill; a maximized and a fullscreen window in S; a window on another workspace during S (two
  workspaces for the row, put back); xeyes in S (the rectangles of its bounding shape stay, shape tracking after the
  recovery).
- C4: the second commit's statement corrected: the unchecked XQueryTree and the unfreed list in sendShapeNotify() are
  reached only when the input is removed again while already removed (refresh(), from show desktop's shape event), not
  at every un-minimize. It rides along as a correctness fix; the memory row is dropped.
- C5: the Hidden clear is guarded by "not shaded" as well; the wrapper state at the end of the constructor branch is set
  explicitly (on, as for any mapped window that is not minimized). The saved shape is restored whenever the property
  exists, also for a window that is not mapped yet or with the option off.
- Corrections of fact: for S the constructor's branch IS entered today and does nothing (not "nothing looks at the
  property"); queryProperty() also leaks its data at the version check (:430).
- Unit test additions: core's ShapeNotify selection survives the recovery; a count larger than the property's length.

Outcome per branch, as it now stands: after an abrupt end of the shell every window that was minimized or hidden by show
desktop is back on the screen and usable when the new shell has started; a saved input shape of its own is restored; an
unusable saved shape gives the whole window; the property is gone.

### The row the Challenger asked for first, run before any code (rows/orderly-showdesktop-o1.txt, 07:35Z, 3 runs)

Orderly restart of the shell (systemctl --user restart unity7) while the desktop is shown, published +unity30: 3 of 3
the terminal comes back viewable, with its whole input shape and without the property (the destructor restored it) -
but still marked hidden: Alt+Tab does not make it the active window and a typed command does not run (3 of 3). So the
hidden mark is left behind by an orderly end as well, without the property. Consequence for the proposal, to be
confirmed by C before it is coded: the mark is cleared at the start of a shell for every window that is viewable, not
minimized by core, not shaded and marked hidden - with or without the property; the input shape is restored only for
windows that carry the property. "Nothing changes when no window carries the property" is therefore replaced by:
nothing changes for a window that is not left marked hidden and carries no property.

### C's point 4, by reading (08:18Z): can the clear of the hidden mark hit a window that is rightly hidden?

The clear runs in every UnityWindow constructor: `mapNum() && !minimized() && !shaded() && (state & Hidden)`, with
Unity's own wrappers off, so `minimized()` is core's answer (or another plugin's wrapper).
Where a UnityWindow is constructed (unity and compiz 0.9.14.2 sources read; nothing here is measured):
1. Shell start and plugin (re)load: for every existing window, from `CompPlugin::windowInitPlugins()` at the end of
   CompWindow's constructor (core window.cpp:6350) or at plugin initialisation. This is the case the change is for.
2. A new window in a running shell: CompWindow is created at the window's creation, before it is mapped. A managed
   (not override-redirect) window cannot be viewable then, because its map request is redirected to the window manager;
   so `mapNum()` is 0 and the clear does not apply. This covers "a new window appears while the desktop is shown".
   An override-redirect window can be viewable at creation, but core gives it no hidden mark (below).
Who sets the mark, and why each rightly hidden window fails the condition:
- core hide() (window.cpp:4680-4707; used by core's minimize, core's show desktop, the private `hidden` flag, shading):
  it unmaps the window; unmap() sets `mapNum` to 0 (window.cpp:1345/1496). Not mapped: no clear.
- core at construction of a viewable window (window.cpp:6273-6328): WM_STATE Iconic gives `minimized` (or `shaded`),
  the mark and an unmap: `minimized()` or `shaded()` is true: no clear (and with the property this is branch M,
  which un-minimizes first). `inShowDesktopMode` and `hidden` are false in a fresh CompWindow.
- core at construction of an unmapped Iconic window (window.cpp:6330-6345): `mapNum` 0, minimized or shaded: no clear.
- Unity's minimize handler and Unity's show desktop (compizminimizedwindowhandler.h:149,175; unityshell.cpp:1365): they
  leave the window mapped with the mark - but only in a running shell, after the constructor; at a constructor such a
  window is one a previous shell (or a previous load of the plugin) left behind, which is what is recovered.
  Unity's enterShowDesktopMode also calls core's (unityshell.cpp:1132) for the windows it did not take itself; those
  are unmapped by core's hide().
- the workarounds plugin's "keep minimized windows" (workarounds.cpp:194): mapped with the mark, but it wraps
  minimized(), which then answers true: no clear. (Option off in our session; by reading only.)
- a window on another workspace/viewport carries no hidden mark in compiz at all.
Not excluded by reading, so a row: a client that sets _NET_WM_STATE_HIDDEN on its own mapped window (unusual; the hint
is the window manager's to set). Rows added to C3's list: (i) desktop shown, then a new window opened: the new window
appears and works, the hidden ones stay hidden, as on the live stack; (ii) a shaded window, a core-minimized window
(started -iconic) and a window on another workspace across a shell start: unchanged.

### C's point 3, measured (rows/orderly-focus-f1.txt, 08:14Z, live stack, 3 runs)
Orderly restart of the shell with a terminal active: 3 of 3 the same window is the active window afterwards and a
command typed at once runs. After the kill, control row: the same (2 of 2 with the prototype, 5 of 5 live). A RECOVERED
window is not active after the start (0 of 4 with the prototype; the desktop is): the window was not the active one
before the restart either (the desktop was), so nothing is lost; the changelog sentence: "no recovered window has the
focus until the user picks one".
