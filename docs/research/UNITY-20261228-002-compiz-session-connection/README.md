# UNITY-20261228-002: compiz crashed at logout when the session manager had gone first

Package: compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity5, on the published +unity4 (`b7ad8f8`). Status: candidate `db5c11a`, not published.
Commits: `1960507` (the change), `db5c11a` (changelog).

## What the user saw

A crash message for compiz at the next login. The session that crashed was ending anyway, so nothing else was lost.
In a long run of ordinary logins and logouts of a test user on the test machine (VirtualBox, the published packages) it happened at 2 of 571 logouts, on 2026-12-27 at 20:01:57Z and on 2026-12-28 at 04:50:53Z.

## Cause

compiz has a connection to the session manager. When the session manager goes away first, `iceProcessMessages()` in `src/session.cpp` meets an I/O error and closes the connection, which frees it. compiz did not note
that. When it ended itself, `CompSession::close()` used the freed connection (to set its restart style) and closed it a second time.

Both dumps show this (`measure/backtraces.txt`): one ended in the first use, in `setRestartStyle()`, the other one step later, in the second close. In the first dump the connection carries the marks of freed memory, and
its transport part already belonged to another object.

The code is upstream's; none of our earlier changes touches these lines.

Launchpad (pages read on 2026-12-28), all without a patch: #203182, #208877 (2008, Invalid) end like our first dump, from `SmcCloseConnection()`. #217947 (2008, Invalid) shows only the last frames. #754059 (2011, closed as
Won't Fix in a clean-up) ends in the same place, but from the callback that watches the connection and not from `SmcCloseConnection()`: that is another order, and this change is not shown to cure it. A comment there already
suspected that the connection is closed twice.

## The change

Three lines in `iceProcessMessages()`: before the connection is closed there, compiz notes that it has none any more. `CompSession::close()` then does nothing. The session's own identifier is not freed in this case; that is a
few bytes at the end of the process.

## Build

`db5c11a`, built on 2026-12-28, 11:12:58Z to 11:32:14Z: 1439 of 1439 tests passed (`build/`). The 24 binary packages have the same names as those of +unity4; none is new. 

Lintian ends with "fail", as for +unity4. Its errors are all Ubuntu's own; our changes touch neither the packaging files nor the CMake files they name:
- `malformed-debian-changelog-version` (a native source package whose version has a revision, as Ubuntu's `...-0ubuntu3` has);
- `package-contains-cmake-private-file`: three files in compiz-dev, one in libcompizconfig0-dev;
- `lacks-ldconfig-trigger` for `libcompizconfig_gsettings_backend.so` in compiz-gnome.

## Measured

Rows 1 to 4 ran in a test root on the build machine, compiz with its core plugin alone, the same library built before and after the change. The session manager there is a stand-in of ours (`measure/sm.c`): it registers
compiz in the ordinary way through libSM and then simply ends. **The link to the field is the two dumps**, not these rows.

| Row | Before | After |
|---|---|---|
| 1. The session manager ends first, then compiz is told to end | 3 of 3 end with SIGSEGV | 7 of 7 end with status 0 |
| 2. compiz ends while the session manager lives: what the manager receives | restart style 2, then 0, then the close | the same |
| 3. Row 1 under valgrind: invalid accesses | 107 | 1, not in the session code (see below) |
| 4. The session manager is gone, compiz runs on for a minute | no processor time used, a new window is managed | the same |
| 5. On the test machine with the published packages: five ordinary logouts, one restart of the shell | - | OWED |

The remaining invalid access is there before and after the change: at the very end of the process compiz destroys its static options in the wrong order. It is a matter of its own (UNITY-20261228-006).

Not claimed: a rate after the change. At 2 of 571 a short run of clean logouts would say nothing.
