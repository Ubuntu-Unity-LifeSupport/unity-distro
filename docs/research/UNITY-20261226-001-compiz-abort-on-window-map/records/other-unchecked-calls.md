# Other unchecked X library calls in compiz, noticed while reading for UNITY-20261226-001

Places noticed while reading for this task; read, not run; none is fixed here except the two marked. The list was
made by a delegated reading of the tree and then checked line by line against the source of our published +unity3
(`4d7ead5`; `src/` is the same as Ubuntu's 1:0.9.14.2+25.10.20250930-0ubuntu3 except `src/session.cpp` and one hunk
of `src/window.cpp`). Line numbers are of that tree. None of them was seen happening. Every one needs a program that
is already connected to the user's display, and most need an X call to fail at a particular moment (a window that
has just gone, or no memory); the outcomes are a wrong value used once or, at worst, an end of the window manager
like the one this task fixed. Which plugins the Unity profile loads is read from the test machine's
`active-plugins` setting.

## A. A pointer or list used after a call that may have failed (all XQueryTree)

| Place | What is unchecked | What follows |
|---|---|---|
| `src/window.cpp:6978`, `PrivateWindow::reparent()`, first call | result of XQueryTree for the client | `children` freed, ids compared, all unset. **Fixed in +unity4 (`d9da6ad`).** |
| `src/window.cpp:6991`, same function, second call | result of XQueryTree for the root | the list just freed is walked at 7074-7096 and freed again at 7099 (only if the client had children; otherwise a stale count with a null list). **Fixed in +unity4 (`d9da6ad`).** |
| `src/screen.cpp:5475`, screen initialisation | result of XQueryTree for the root | `children` and `nchildren` unset, looped over at 5484-5498, freed at 5510. Only at the start of compiz. |
| `src/stackdebugger.cpp:146`, `StackDebugger::loadStack` | result of XQueryTree for the root | the list freed at 142 is not cleared, so after a failed call it is read at 216-221 and freed again. Only with debug output switched on. |
| `gtk/window-decorator/gtk-window-decorator.c:357`, `main` | result of XQueryTree for the root | loops over `children[i]`; the list is never freed. The GTK decorator, not used by Unity. |

The same function's return for an override-redirect window without releasing the server grab (6971-6972) is also
**fixed in +unity4 (`3978659`)**; it is described in the card.

## B. A result that may be null, used without a test

| Place | Call | What follows |
|---|---|---|
| `plugins/composite/src/screen.cpp:786-790`, refresh rate detection | XRRGetScreenInfo | passed straight to XRRConfigCurrentRate and freed. Loaded by default. |
| `plugins/compiztoolbox/src/compiztoolbox.cpp:403-404` | XRenderFindVisualFormat | `format->type` read. Loaded by default. |
| `plugins/wallpaper/src/wallpaper.cpp:54-56` | XRenderFindVisualFormat | `format->type` read. Not loaded by default. |

## C. Values read after a call whose result is not looked at (no pointer involved)

| Place | Call | What follows |
|---|---|---|
| `plugins/composite/src/pixmapbinding/src/pixmapbinding.cpp:88`, `PixmapBinding::bind` | the window attributes query (its bool result ignored) | `map_state`, `width`, `height`, `border_width` read from an unset structure if the window is gone; a wrong decision to bind a pixmap. The most reachable of this section. |
| `src/window.cpp:7187`, `manageFrameWindowSeparately` | queryFrameAttributes | an unset attributes structure goes to createCompWindow. The comment above it expects the failure. |
| `src/window.cpp:7226`, `PrivateWindow::unreparent()` | XQueryTree | `parent_return` compared with the wrapper; an unset value normally gives "not alive", the right answer. |
| `plugins/scale/src/scale.cpp:1764` | XQueryPointer | `mask` tested. Loaded by default. |
| `plugins/opengl/src/screen.cpp:1307, 1318` and `1456-1542` | glXGetConfig, glXGetFBConfigAttrib | `value` and `alpha` may be unset or left from the call before. Loaded by default. |
| `plugins/composite/src/screen.cpp:223` | XCompositeQueryVersion | major and minor compared. Loaded by default. |
| `src/screen.cpp:5259`, `plugins/opengl/src/screen.cpp:1295` | XGetVisualInfo | the count is tested, not the pointer; matters only without memory. |
| `plugins/imgsvg/src/imgsvg.cpp:515` | XGetWindowAttributes | `attr.depth` goes to XCreatePixmap from an unset structure if the window is gone. Not loaded by default. |
| `plugins/rotate/src/rotate.cpp:825, 874` | XQueryPointer | `x`, `y` passed on. Not loaded by default. |

## Seen in passing, another kind

| Place | What |
|---|---|
| `src/window.cpp:5089` and `5109`, the icon made from a WM_HINTS pixmap | `XDestroyImage (image)` at 5089, then `image->depth` is read at 5109 for every pixel that the mask does not blank: a read of freed memory whenever a window gives its icon as a pixmap. |
| `src/window.cpp:248` and `275`, `PrivateWindow::updateWmHints()` | `iconChanged` has no start value and is then combined with `|=`. |

What the X library does on a failed reply was read from the installed libX11 1.8.13 by disassembly: XQueryTree,
XQueryPointer and XShapeGetRectangles leave their output arguments untouched; XGetWindowProperty and
XGetTextProperty always set theirs. Every XGetWindowProperty result in compiz core and the loaded plugins is
checked before its data is used.
