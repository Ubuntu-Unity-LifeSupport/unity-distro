# UNITY-20261229-012: compiz goes down when the plugins reload just after a window was closed

Package: compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity5 (published). The code is commit 211583f.

## What happens
1. A window is closed. CompWindow::destroy () takes it out of `windows`, puts it into `destroyedWindows`, sets its id to 0. While a close animation runs, the animation plugin holds it (incrementDestroyReference, animation.cpp:3017; the only holder in compiz and none in Unity's plugin).
2. The list of plugins changes. PrivateScreen::processEvents () reloads them in one place, at its start, before it reads an event (screen.cpp:815-819).
3. The reload visits `windows` only: _finiPluginForScreen (plugin.cpp:336), allocPluginClassIndex and freePluginClassIndex (window.cpp:64-83). The closed window keeps its plugin objects and its old number of slots.
   The hold can be lost for good: low graphics has no animation plugin, so at a switch to it the plugin goes, the closed window is not visited, and nothing drops the hold any more. The window then stays in `destroyedWindows` for the rest of the session, until its XID is used again (event.cpp:1434) or animation comes back. So the crash may come long after the close.
4. The closed window is deleted, ~CompWindow calls finiWindow of every plugin of the NEW list; PluginClassHandler::get reads pluginClasses[mIndex.index] without a look at the size.

## Evidence
- Dump of 2026-12-29 19:48:51Z: removeDestroyed > ~CompWindow > windowFiniPlugins > finiWindow (plugin.h:349), object pointer -1. The window: id 0, destroyed, serverId 48234510 (an xterm closed 0.17 s before), pluginClasses.size () 17. mIndex.index 17.
- Repeat on purpose: see the table in the card.
- 100 switches without closing a window: 0.
- One earlier crash (workarounds.cpp:707, no dump) fits the same cause: the kept object holds the plugin's count above zero, so the index is not freed and the slots of the LIVE windows are not cleared (the destructor of PluginClassHandler does not clear them; only the resize in freePluginClassIndex does). Probable, not proven.

## Repair
Before the plugins are reloaded, the closed windows go: every hold is dropped (the same loop as for an XID that is used again, event.cpp:1446) and removeDestroyed () deletes them while all their plugins are still loaded. One new function, called in one place.
Seen by the user: a close animation that runs at the moment of a plugin reload ends at once.

## Instead of
Visiting `destroyedWindows` in the three places. More code; finiWindow, and for new plugins a constructor, would run on windows whose id is 0 between other plugins' unload; the animation's hold would go only in the middle of the unload, and the window would still be there for the plugins loaded after it.

## Questions to be tried hard
1. Can anything hold a CompWindow pointer across the start of processEvents that a normal deletion at the END of processEvents would not already have to survive?
2. ~PrivateAnimWindow calls mWindow->destroy () for its hold after the loop has dropped it: destroyRefCnt becomes -1, destroyed is already true, so nothing is counted twice. Right? The same happens today on the XID path.
3. A window destroyed DURING the reload: no X event is read inside updatePlugins. Can a plugin's unload or load destroy a window by itself?
4. Is there another way to a reload that does not pass here (the first load at start, screen.cpp:4902-4906 with the draft, has no destroyed windows)?
5. A loop on destroyRefCnt that is negative: guarded by > 0.

## Test
compiz' own suite has PluginManager tests with a mocked screen and no real CompWindow; a test of this needs a window with a private part and an X connection. To be looked at; if it cannot be had, the rows are the test.
Rows: the same close-and-switch series on the build, at least 3 x 40; 100 switches without closing; reload while three windows close; close animation still seen in ordinary use; a plugin list changed by hand.

## After the Challenger (APPROVE WITH CHANGES, code unchanged, REVIEW.md)
Rows added, each on the old and on the new build:
a) close a window, switch to low graphics, open nothing, wait, switch back; the same with a new xterm that gets the same XID.
b) count the log line "Private index value ... already stored in screen"; if the old build never shows it, the row is dropped.
c) change a plugin AFTER animation in the list, so that animation stays loaded while its closing window is deleted.
Not checked by the Challenger: nested main loops inside other libraries during a plugin's load; the restack and dodge chains of the animation to the end (row c is for them).
