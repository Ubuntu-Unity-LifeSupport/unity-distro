UNITY-20261226-001: Design Challenger, 2026-12-26 about 02:33-02:40Z. Verdict: APPROVE WITH CONDITIONS.
A summary of its findings (the review was made by a separate reader of the design, the compiz tree and the X server source):
1. Server reading incomplete: a grab only mutes READ interest (os/connection.c:1103-1113); the fd stays in epoll; any
   event other than IN/OUT becomes X_NOTIFY_ERROR (os/ospoll.c:638-655) and ClientReady calls CloseDownClient at once
   with no grab check (os/connection.c:597-602). A client that simply exits is closed down under another client's grab;
   no failed write is needed. The AbortClient route also holds. The server grab does not nest (dix/dispatch.c:1168-1199).
2. Cause consistent with the core, no equal alternative: libX11 1.8.13-1ubuntu0.1 (builder copy, disassembled by the DC)
   sets *children = NULL first thing after a successful reply and leaves all four outputs untouched only when _XReply
   returns 0; an allocation failure would have left NULL. Grab in force at 6957; attribute query a real round trip.
3. Row 2 attribution: per-thread flag (not a stack); save the window id at XQueryTree entry; print retval, window id,
   reparent's return, pid; the same probe set before and after and a fresh before with it; count survived failed calls
   (at least 5), not runs. The entry probe widens the race (say so). Row 4 is a regression row only.
4. Override-redirect return: leaks the grab, reachable as designed (event.cpp:2092-2100, window.cpp:5618, 6971;
   updateAttributes returns early for such windows, window.cpp:4455). Ends at compiz's next ungrab. RECOMMENDS taking
   the ungrab along as its own hunk, said as "read, not run".
5. Both exits are before any change (first state change 6993). Returning false on the second failure is right; the
   second exit is reachable only through an allocation failure in Xlib: read only, cannot be run.
6. "Today the freed list is read and freed twice" holds only if the client had children.
7. A gone window: core copes (guarded uses listed; XUnmapWindow at 1506/1509 on None unguarded -> X errors); decor
   guards the frame; Unity's plugin not checked.
8. A window NOT gone: its own MapNotify retries reparent() (show() raises pendingMaps, 4744; event.cpp:1518-1526). One
   state the existing exits cannot produce: alive, viewable, managed, never retried, from the constructor paths or the
   MapNotify caller itself after an allocation failure. To be named; not a blocker.
9. No unit-test seam: true. Reason corrected: on amd64 xorg-gtest is off because libxorg-gtest-dev is commented out in
   debian/control:42 and CMakeLists.txt:209 falls back (the -DBUILD_XORG_GTEST=OFF flag is armel/armhf only).
10. Nothing else in reparent() required.
11. Confirm target has the same libX11 build; say where "6 to 7 s frozen" comes from (journal timestamps).
Conditions C1-C7: the probe as in 3; text corrections (1, 6, 8, 9); report lists the second exit, allocation-failure
cases and the override-redirect hunk as read, not run; row 3 also checks _NET_ACTIVE_WINDOW names a live window and
typing reaches it, another client answers promptly (no grab left), the launcher icon is gone; regression rows: a window
that withdraws and remaps itself, an override-redirect window mapped right after creation, compiz restart with one
minimized and one shaded window, a short-lived ordinary client loop under load without the tracer before and after;
before the series stackcmp, target clock, idle lock; the task branch starts from the source +unity3 was built from.
