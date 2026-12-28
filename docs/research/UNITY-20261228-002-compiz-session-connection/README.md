# UNITY-20261228-002: compiz crashed at logout when the session manager had gone first

Package: compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity5, on the published +unity4 (`b7ad8f8`). Published 2026-12-28T13:36:30Z (snapshot `unity-resolute-20261228-002`); live check: `gate/target-verification.txt`.
Commits: `1960507` (the change), `db5c11a` (changelog).

## What the user saw

A crash message for compiz at the next login. The session that crashed was ending anyway, so nothing else was lost.
In a long run of ordinary logins and logouts of a test user on the test machine (VirtualBox, the published packages) it happened at 2 of 571 logouts, on 2026-12-27 at 20:01:57Z and on 2026-12-28 at 04:50:53Z.

## Cause

compiz has a connection to the session manager. When the session manager goes away first, `iceProcessMessages()` in `src/session.cpp` meets an I/O error and closes the connection, which frees it. compiz did not note
that. When it ended itself, `CompSession::close()` used the freed connection (to set its restart style) and closed it a second time.

What shows what (`measure/`):
- **The two dumps** (`backtraces.txt`) show compiz using the connection in `CompSession::close()` after it was gone: the first one in the second close, the second one a step earlier, in `setRestartStyle()`. They do not show who had closed it before. In the
  first dump the connection carried the marks of freed memory; that reading of the memory is not included here.
- **The run under valgrind** (`valgrind-extract.txt`) shows the whole order in one report: the connection is made in `CompSession::init()`, freed by `IceCloseConnection()` called from `iceProcessMessages()`, and then used in `setRestartStyle()` called from
  `CompSession::close()`.

The code is upstream's; none of our earlier changes touches these lines.

Launchpad (pages read on 2026-12-28), all without a patch: #203182, #208877 (2008, Invalid) end like our first dump, from `SmcCloseConnection()`. #217947 (2008, Invalid) shows only the last frames. #754059 (2011, closed as
Won't Fix in a clean-up) ends in the same place, but from the callback that watches the connection and not from `SmcCloseConnection()`: that is another order, and this change is not shown to cure it. A comment there already
suspected that the connection is closed twice.

## The change

Three lines in `iceProcessMessages()`: before the connection is closed there, compiz notes that it has none any more. `CompSession::close()` then does nothing. What libSM keeps for the connection (its own object and the identifiers of the session) is then not freed; that is about 220 bytes at the end of the process.

## Build

`db5c11a`, built on 2026-12-28, 11:12:58Z to 11:32:14Z: 1439 of 1439 tests passed (`build/`). The 24 binary packages have the same names as those of +unity4; none is new. 

Lintian ends with "fail", as for +unity4. Its errors are all Ubuntu's own; our changes touch neither the packaging files nor the CMake files they name:
- `malformed-debian-changelog-version` (a native source package whose version has a revision, as Ubuntu's `...-0ubuntu3` has);
- `package-contains-cmake-private-file`: three files in compiz-dev, one in libcompizconfig0-dev;
- `lacks-ldconfig-trigger` for `libcompizconfig_gsettings_backend.so` in compiz-gnome.

## Measured

Rows 1 to 4 ran in a test root on the build machine, compiz with its core plugin alone, the core library built twice in that root with the same flags, from the source of +unity4 and with the change (`src/session.cpp` as in `1960507`). **These are not the packaged builds.** sha256 of `libcompiz_core.so.0.9.14.2`: before
`60251f65e2ca0f63be856f09d839d37b3ff8ff0bb497b269b01f92405798727a`, after `9aa6de36f973d1fbfb52c3d59cd12a6ef70b9cf76bec837731e206bf03909e1a`. The session manager there is a stand-in of ours (`measure/sm.c`): it registers
compiz in the ordinary way through libSM and then simply ends. **The link to the field is the two dumps**, not these rows.

| Row | Before | After |
|---|---|---|
| 1. The session manager ends first, then compiz is told to end | 3 of 3 end with SIGSEGV (frames not recorded) | 7 of 7 end with status 0 |
| 2. compiz ends while the session manager lives: what the manager receives | restart style 2, then 0, then the close | the same |
| 3. Row 1 once under valgrind: reports of invalid access. Both runs end with status 0; before the change probably because valgrind keeps freed memory apart | 107 | 1, not in the session code (see below) |
| 4. The session manager is gone, compiz runs on for a minute | no processor time used, a new window is managed | the same |
| 5. On the test machine, the published packages and this build: five ordinary logouts, one restart of the shell (SIGHUP, as `killall -1 compiz` does) | the 2 of 571 above | 5 of 5 logouts end, compiz gone at once; the shell is back after the restart; no new crash file, none changed |

Row 5 (`raw/row5-logouts.txt`, `raw/row5-restart.txt`): the first script ended compiz with SIGTERM. That is the order to end, not to restart: compiz leaves cleanly and the service, which restarts it only after a failure, does not bring it back; this is so by the code and the service file, and the change does not touch it.
So the restart was run again with SIGHUP. compiz keeps its process number there: it starts itself again in place, and the journal shows its 26 plugins unloaded and started again (`raw/row5-restart-journal.txt`). An older crash report of the same user was moved away before the row, because it could have hidden a new one.

The remaining report is there before and after the change (both in `valgrind-extract.txt`): at the very end of the process compiz destroys its static options in the wrong order. It is a matter of its own and not repaired here.

Row 2 was run twice. In the first pair the stand-in did not yet write down the restart style, so the second pair (`ordold2`, `ordnew2`) is the one in the table; both pairs ended with status 0.

Not covered by the stand-in: a session manager that asks compiz to save or to end before it goes; one that goes at the same moment at which compiz is told to end (the rows wait two seconds); a second connection of this kind; plugins beyond the core.

Not claimed: a rate after the change. At 2 of 571 a short run of clean logouts would say nothing.
