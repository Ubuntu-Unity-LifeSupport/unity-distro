# UNITY-20261214-010: Design Challenger, round 1 (2026-12-19), with the coordinator's two points

REVISE. As designed, Candidate A would not fix the dialog. After the fix, my recommendation is DEFERRED.

**1. Blocking: the process fallback match is thrown away by the class filter.** For WM_CLASS "soffice","Soffice" the target class becomes "Soffice" and `filter_by_wmclass` is FALSE (bamf-matcher.c:1680-1693). In the pid_list loop, a candidate is kept only if its desktop file has no StartupWMClass or that class equals "Soffice" (bamf-matcher.c:1804-1809). The real libreoffice-writer.desktop has `StartupWMClass=libreoffice-writer`; I checked the 26.2.7.3 deb. So even when the trim gives "libreoffice --writer", the candidate is dropped, nothing is found, secondary matching runs, and `bamf_application_new ()` (bamf-matcher.c:2035) still gives the "?". The fix has to let LibreOffice windows past this filter, for example by appending pid_list candidates when the window counts as LibreOffice. Card lines 94-96 need rewriting.

**2. Blocking: the unit tests would pass even though the fix does not work.** The tests/data/libreoffice-*.desktop files have no StartupWMClass. New tests must use desktop files that have it, as the real ones do, or they repeat the false positive in finding 1.

**3. Non-blocking: the card's "join by pid" claim is wrong (README:49-51, 96).** bamf has no grouping by pid for windows without a hint. The welcome and tip-of-the-day dialogs join Writer through the transient-for check, which applies only to non-normal windows (bamf-matcher.c:1878-1890). The other path, secondary matching, needs a window with the same class and instance already in the app (bamf-application.c:775-805). A NORMAL "soffice" window of a running process would get its own app today. Record the dialog's `_NET_WM_WINDOW_TYPE` and `WM_TRANSIENT_FOR` in the evidence.

**4. Non-blocking: a new app created from the dialog takes "Soffice" as its wmclass (bamf-matcher.c:2040).** The later `libreoffice-writer` window then reaches that app only through the `else if (!best)` branch at bamf-matcher.c:1916-1919. Test this ordering explicitly: dialog first, then the Writer window, then module changes.

**5. Non-blocking: limits of the trimming change.**
- Restrict "options only" to the libreoffice/ooffice/soffice prefix. The general good-prefix branch at bamf-matcher.c:450-454 must stay the same for wine, steam, sol and unity-control-center.
- The prefix regex sees "soffice.bin" before the `.bin` suffix is stripped, so it needs `^soffice(\.bin)?$`.
- Arguments containing `=` are already skipped (bamf-matcher.c:429).
- Keep all options rather than only the first. `--nologo --writer` and `--writer` will still differ, which is acceptable.
- Third-party Exec lines with file or template arguments now collapse into "libreoffice --writer" and share one table entry. The order of the candidate list (bamf-matcher.c:735-737) then decides which desktop file wins.
- Plain `soffice.bin` trims to "libreoffice", which matches both startcenter and xsltfilter.desktop. Check that xsltfilter is hidden.

**6. Non-blocking: what changes when "soffice" is added to `is_libreoffice_window`.**
- At bamf-matcher.c:2278, "soffice" SPLASHSCREEN and TOOLBAR windows are no longer handled at all. That removes a possible "?" for the splash, but floating "soffice" toolbars disappear from bamf.
- At bamf-matcher.c:1582/2072, these windows no longer get a hint from `registered_pids` (RegisterApplicationForPid).
- Test both cases.

**7. Packaging (non-blocking).** The change touches only src/, which is the daemon. libbamf3's symbols and ABI do not change. Still, every binary is rebuilt as +unity1, and libbamf3-dev depends on the exact same version, so publish them all together. Check whether the build runs the tests (dh_auto_test) and what build dependencies it pulls (gtk-doc, vala, introspection). -dbgsym packages are generated automatically.

**Coordinator point 1: reading GIO_LAUNCHED_DESKTOP_FILE instead.** GLib sets `_PID` to the pid it spawned, here 4807, the process named in the unit, not soffice.bin (4901). Matching on the exact pid therefore fails for LibreOffice. Matching on any ancestor pid works, but it then also catches every descendant: programs started from an xterm or mate-terminal, and helpers a file manager launches. Their windows with unknown classes would be folded into the terminal's icon, which is worse than a "?".
- Priority: it would have to sit last, after the pid_list stage, and skip the class filter just as finding 1 requires. At that position it fixes only first windows with unknown classes.
- Spoofing: a process can set the variable in its own environment, but that only decides its own icon, so this is not a real concern.
- Apps not launched through GIO (from a terminal, autostart or a script) gain nothing.
- Upstream: bamf has been dormant since 2022, so both options mean carrying our own fork.

The general option is broader but has a real misgrouping risk. The LibreOffice-specific option is narrow and safe once finding 1 is fixed. I recommend the specific option alone, not both.

**Coordinator point 2: value against cost.** What the user sees is a "?" icon while the recovery dialog is open after a crash, and it goes away after one click. The cost is a fork of a core component we would maintain, its first publication, a full rebuild and publication of all the bamf binaries, and a design that, as findings 1 and 2 show, takes more than the card assumed. My recommendation: DEFERRED. Keep this analysis and the corrected design (findings 1-6) on the card, and implement it only when bamf is forked for some other reason.
