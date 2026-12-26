UNITY-20261226-001: reading of the core, 2026-12-26 about 02:15Z. Core of 01:31:04Z (session on the unity +unity29 test build),
compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity3, read with compiz-core-dbgsym +unity3 unpacked beside it.
Full gdb output: core-reading-gdb.txt. The core file itself is not in this repository. Summary:
- abort from free() via XFree at src/window.cpp:6982, PrivateWindow::reparent(), the XFree (children) in the
  "parent_return != root_return" branch after XQueryTree; processMap() 5619; _handleEvent event.cpp:2100, MapRequest
  for window 0x3600009, serial 21461; thread 1.
- window: gnome-screenshot / Gnome-screenshot, 1280x800+0+0, depth 24, not override-redirect, unmapped, unmanaged.
- outputs untouched: children 0x7a0bed8b43e5 (libxcb.so.1 text), nchildren 0x7ffe, root_return == dpy value
  0x5f3473d96e90, parent_return 0x5f347632c2f0 (heap). Concluded: XQueryTree failed, unset pointer freed.
- not in the core: XQueryTree's return value; why the window was gone under the server grab; anything on the first
  abort (01:26:24Z) beyond the journal line.
