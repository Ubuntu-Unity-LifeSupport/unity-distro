UNITY-20261226-001: Launchpad pages read on 2026-12-26 about 02:31Z (public pages).
- LP #758680: "compiz crashed with SIGSEGV in free()", 2011-04-12, Ubuntu 11.04, unity 3.8.6-0ubuntu1; stack free, XFree,
  PrivateWindow::reparent(), PrivateWindow::processMap(), CompScreen::handleEvent; Unity: New, unity (Ubuntu): New;
  duplicate of #758307; no patch.
- LP #758307: "compiz crashed on initial load of Java Citrix Client/Inkscape in PrivateWindow::processMap()", 2011-04-12,
  Fix Released (Unity 3.8.8; patch 00_bzr_fix_crash_with_some_apps.patch); its own stack starts in processMap(), no
  reparent(); 34 duplicates.
- LP #1217385: "compiz assert failure: *** Error in `compiz': munmap_chunk(): invalid pointer ...", 2013-08-27, Ubuntu
  13.10, unity 7.1.0; stack __libc_message, malloc_printerr, XFree, PrivateWindow::reparent(), processMap(); New;
  duplicate of #1138215 (404).
- LP #1225517: same title form, 2013-09-14, 13.10; XFree, ?? (libcompiz_core), processMap(); New; duplicate of #1138215.
- LP #1553326 (2016-03-04) and #1553751 (2016-03-06): "compiz crashed with SIGSEGV in __GI___libc_free()", Ubuntu 16.04,
  compiz-core 1:0.9.12.2+16.04.20160209-0ubuntu1; __GI___libc_free, XFree, ?? (libcompiz_core), processMap(),
  _handleEvent; New; duplicates of #1551866 (404). No patch on any.
