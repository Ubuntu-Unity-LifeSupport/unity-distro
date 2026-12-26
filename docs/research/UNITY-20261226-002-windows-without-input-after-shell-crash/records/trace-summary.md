UNITY-20261226-002: what the new shell does with a left-behind window, TRACED (rem.bt; rows/tr-S-merged.txt,
rows/tr-M-merged.txt; 2026-12-26 07:24-07:26Z; published unity +unity30, compiz +unity4; one run per branch).

Branch S (desktop shown, shell killed):
- old shell: SHOWDESKTOP FadeOut -> a remover is made for the window (queryProperty returned 0), saveInput, an empty
  input shape set (XShapeCombineRectangles kind 2 with no rectangles), removeInput returned 1. Read: input EMPTY,
  _NET_WM_STATE hidden, WM_STATE Normal, property present.
- new shell: NO remover call and no handler call for the window at all - nothing constructs a remover, so the recovery
  code in the remover's constructor does not even run. Read: unchanged (viewable, EMPTY, hidden, property).
- launcher shortcut, press 1: CORE CompWindow::unminimize -> UnityWindow::unminimize (no handler, does nothing) ->
  XMapWindow. Read: state focused, input still EMPTY, property still there. Press 2: nothing at all.

Branch M (window minimized, shell killed):
- old shell: CORE minimize -> UnityWindow::minimize -> HANDLER setVisibility 0 -> remover made (queryProperty 0),
  saveInput, empty shape set. Read: viewable, EMPTY, hidden, WM_STATE Iconic, property present.
- new shell: XUnmapWindow of the window (core hides an Iconic window); then the constructor's branch for a window with
  the property: CORE unminimize -> UnityWindow::unminimize (no handler yet: nothing); CORE minimize ->
  UnityWindow::minimize -> HANDLER setVisibility 0 -> a NEW remover (queryProperty returned 0 - the inverted test),
  saveInput (it saves the current, empty shape as "no shape"), empty shape set again. Read: UNMAPPED, EMPTY, hidden,
  Iconic, property present - and Unity now holds a minimize handler for a window that core has unmapped.
- launcher shortcut, press 1: CORE CompWindow::unminimize ten times, UnityWindow::unminimize NOT called, XMapWindow
  twice. Read: viewable, WM_STATE Normal, input still EMPTY, property present (the picture does not show the window).
  By reading (unityshell.cpp:3561-3583): on the unmap notify of a window with mapNum 0 Unity switches its own
  minimize/unminimize wrappers OFF, so the first un-minimize goes through core alone and never reaches Unity's handler,
  which still holds the removed input; the map switches the wrappers on again.
- press 2: CORE unminimize -> UnityWindow::unminimize -> HANDLER setVisibility 1 -> XShapeCombineMask None (input back
  to the whole window) -> restoreInput returned 1 -> remover destroyed, property deleted. Read: whole, focused, no property.

What follows for a fix: making queryProperty() work is NOT enough by itself.
- S: nothing in the new shell constructs a remover for a window that carries the property; the place that already looks
  for the property is UnityWindow's constructor (WindowHasInconsistentShapeRects), and it only replays a minimize.
- M: the constructor's replay ends with Unity's handler holding a window that core has unmapped and with Unity's own
  wrappers switched off for it, so the first activation cannot undo it.
