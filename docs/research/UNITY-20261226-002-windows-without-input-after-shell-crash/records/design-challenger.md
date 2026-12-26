UNITY-20261226-002: Design Challenger round 1, 2026-12-26 about 07:29-07:35Z. Verdict: APPROVE WITH CONDITIONS (cause and
branch S stand; branch M not approved as written; two corrections to the remover change). Summary:
1. M: "first Alt+Tab brings it back" is contradicted by the rows: a core-minimized window is unmapped (mapNum 0) and the
   switcher counts only mapped windows (launcher/WindowedLauncherIcon.cpp:268-281, PluginAdapter.cpp:628; with
   alt_tab_bias_viewport true an icon without such a window is not in the switcher, :417-433); kill-k1 M runs: still
   unmapped after Alt+Tab. The launcher path is sound (FocusWindowGroup force-unminimizes when mapNum is 0,
   PluginAdapter.cpp:956-972). RECOMMENDS: un-minimize the window in the recovery - matches the orderly restart and S,
   keeps it in Alt+Tab, does not rely on the wrapper rule at a later map. Needs a trace of core unminimize in the
   constructor while pendingUnmaps is 1 (window.cpp:6315-6327).
2. restoreInput() ends with XShapeSelectInput(mShapeMask) and mShapeMask is 0 in the constructor path (inputremover.cpp:94,
   553, 578): the recovery would switch off core's ShapeNotify selection for the window (core selected it at
   window.cpp:6225-6226). Set mShapeMask = XShapeInputSelected() before the constructor's restore; assert in the unit test.
3. Do not go through GetInputRemover(): it wraps the remover in WindowInputRemoverLock, whose constructor calls save()
   and remove() (inputremover.h:123-128). Use a bare temporary compiz::WindowInputRemover (dpy, id, id); its destructor
   already deletes the property (:138-146).
4. The second commit's claim is wrong: the unchecked XQueryTree branch runs only when mRemoved is true, i.e. on a repeated
   remove (refresh(), from ShowdesktopHandler::HandleShapeEvent), not at every un-minimize. Safe to ride along with the
   claim corrected; the memory row shows nothing.
5. Orderly restart with the DESKTOP SHOWN is unmeasured and probably broken the same way: ~UnityWindow drops the
   show-desktop handler (input restored, property deleted) but nothing clears Hidden; the next shell sees viewable +
   Hidden + no property and the new branch is not entered. If a row confirms it: key the Hidden clear on "viewable, not
   core-minimized, not shaded, Hidden", not on the property - or a separate task.
6. The three faults as stated (also :430 leaks propData; for S the constructor branch IS entered and does nothing).
7. The shape window is the client; restoring on the client is enough; transients have their own handler and property.
8. Clearing Hidden for S at that point is right (managed true; precedent in the present replay); add !shaded to the guard;
   core does not carry show-desktop across a restart.
9. queryProperty walked: pass Unsorted on restore from the property (a wrong claimed ordering is a BadMatch); bound from
   the property's own length: one read, nLeft == 0 and nItems == 3 + 4 * count, cap about 32768.
10. Wrapper state explicit per branch; restore the shape whenever the property exists, also with mapNum 0 or the option off.
11. Unit test realistic: tests/test-input-remover builds inputremover.cpp standalone; tests/dummy-xorg-test-runner.sh and
    xserver-xorg-video-dummy exist. Add cases: the ShapeNotify selection; a count larger than the property.
12. Overstated: Alt+Tab for M; the leak frequency; "nothing changes without the property" hides finding 5.
Conditions: C1 re-decide M (un-minimize recommended, with a trace) and rewrite rows 1 and 5; C2 bare temporary, mShapeMask,
Unsorted, length-derived bound; C3 rows: orderly restart with the desktop shown before and after, compiz --replace in S and
M, a transient dialog minimized with its parent then the kill, a maximized and a fullscreen window in S, a window on
another workspace during S, xeyes in S; C4 correct the leak statement, drop or replace row 8; C5 !shaded guard, wrapper
state explicit per branch.
