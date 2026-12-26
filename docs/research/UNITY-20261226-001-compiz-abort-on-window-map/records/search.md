UNITY-20261226-001: is it known, is it fixed - a delegated search, 2026-12-26 about 02:20-02:25Z (search only).
Result: KNOWN_NOT_FIXED. The Launchpad pages were then read again: launchpad-pages.md.
- Upstream 0.9 (git.launchpad.net/compiz) head ff7ff00fb3c4 "Release to questing" 2025-09-30: src/window.cpp identical to
  Ubuntu's 0ubuntu3; the unchecked XQueryTree + XFree (children) at lines 6969-6980; same line in tags 0.9.7.6, 0.9.12.2,
  0.9.14.2. Last commit to window.cpp 5cdbbd92eac6 (2022-08-15). The 0.8 line (gitlab compiz-core, compiz-reloaded) has no
  such code.
- Launchpad, apport reports with the stack XFree <- PrivateWindow::reparent() <- processMap(): LP #1217385 (2013, abort
  "munmap_chunk(): invalid pointer", New, duplicate of #1138215 which is 404), #1225517 (2013), #1553326 and #1553751
  (2016, SIGSEGV in free(mem=0xffffffffffffffff), duplicates of #1551866 which is 404), #758680 (2011, duplicate of
  #758307, Fix Released 2011 for a different stack). None names XQueryTree; no patch seen.
- Debian BTS, Red Hat bugzilla, Arch AUR (0.9.14.2-12, five patches), Gentoo: nothing on this spot.
- Newest: Ubuntu tenacious/stonking/resolute all 1:0.9.14.2+25.10.20250930-0ubuntu3 (same lines); Debian has only 0.8.
- Gaps: the two 404 master bugs; git log -S of the block; merge proposals; mailing lists.
