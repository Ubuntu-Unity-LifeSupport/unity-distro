# UNITY-20261229-008: the session ends when a program to restart is gone; UNITY-20261230-002: commands systemd changes

cinnamon-session 6.4.2-1+unity15, published on 1 January 2027, 23:40 UTC; live check `gate/live-check.txt`.

## 1. The session manager crashes, and the session ends with it
**Shown with the published +unity14: in 4 of 5 logins the session ended.** A small program of our own, started by cinnamon-session with `X-GNOME-AutoRestart`, is killed by a plain signal after its file was moved away, as after a
removal or a downgrade of its package. First seen on 29 December 2026 at a power-off after a downgrade (task board; the crash file of that day was overwritten by these rows).

**Cause.** `csm_autostart_app_restart()` stops the program first and ignores that error ("Not running"): it frees it, but hands the same variable to the start. When the start fails too, GLib uses the freed error ("GError set over the
top of a previous GError") and the caller prints it. In the fifth login nothing went wrong; probably the bus reported the end before the process did, and then the stop succeeds (not in the log).

**Repair.** One line, `g_clear_error()`. New test in the package build, `test-autostart-app`: it stops with GLib's message every time without the line.

**Elsewhere.** `master` of linuxmint/cinnamon-session has the same line (looked up on 1 January 2027); a search of its issues for GLib's message finds none.

**Seen by the way, not repaired:** the login right after such an end stood on a black screen for up to a minute. `xdg-desktop-portal-rewrite-launchers` asks for gvfsd, whose start waits for
`graphical-session-pre.target`, which waits for that service; it gives up after 25 s. Counted in target's journal of 20 days (the count was not
kept as a file): 3 of 1893 starts of that service took longer than 5 s, two of them from these rows.

## 2. Autostart commands with a dollar sign, a backtick or a backslash
**Shown with the published stack:** 33 entries at a real login, 20 right, 13 wrong; every wrong one has one of the three signs in an argument (`rows/u14-commands.txt`; 38 lines also as single units, `rows/argv-units.txt`; the six lines
marked there are three that are no valid desktop file and start nowhere, a bare `#a` and two with `~/`, where systemd does what a person means). systemd 259
writes the sign with a backslash into the unit and the backslash stays, or drops backslashes. systemd issue 36044, open.

**Repair.** The function that decides which entries the session manager keeps for itself has one condition more: an argument of `Exec`, split by GLib's own parser, has one of the three signs. Our generator is built from the same
function and switches off systemd's unit of each such entry in the Unity session, so each starts once.

**Left as it is:** an entry with an EARLY `X-GNOME-Autostart-Phase` (Panel and so on) and such a command still runs with the wrong command: kept by the session manager, the login would wait up to 30 s for it.

**What such an entry loses:** it starts some seconds later, has no unit of its own, and a bare `~/` in front of an argument is not expanded (an entry with both signs did not work before).

**Not in this release:** restarting programs that are no session clients (second half of UNITY-20261230-002). UNITY-20261201-011 is closed: no road to that assertion was found.

## Tests and rows
In the package build: main-context, autostart-app (new), autostart-skip (13 commands more): 3 of 3. The new test against the old code: fails every time (`rows/unit-test-old-code.txt`).

On target, 1 January 2027, from 22:42 UTC; every "login" is a restart of LightDM with automatic login.

| Row | +unity14 | +unity15 |
|---|---|---|
| The program's file is gone, the program is killed | session ended in 4 of 5 logins (`u14-gone.txt`) | session lives in 10 of 10, each with "Couldn't stop app: Not running" in the log, the road of the fault (`u15-gone.txt`) |
| The same, the file is there | comes back once, 1 of 1 | 2 of 2 |
| 33 entries at a real login | 20 right | 32 right, each once: first login after the upgrade, two more logins, cold start, reboot (`u15-commands-logout.txt`, `u15-ends.txt`); the 33rd is the early phase above |
| Upgrade in the running session, then a reload | | nothing started again, 32 and 32 (`u15-upgrade-in-session.txt`) |
| An entry changed from plain to `$HOME` and back between logins | | once each time, right each time |
| Logout with such a loop running | 3 of 3, loop gone | 3 of 3, loop gone |
| The session manager ended by a signal, from the journal (`u15-ends.txt`) | 4 in the time of the first row | 0 in 24 sessions; no GLib message |
| Programs of the session | 73 kinds | the same, one `bash` more, which is the row script |

An earlier count of the crashes looked at the crash file and at words that systemd does not write; it would have missed them. It was replaced after the Verifier's remark.

A first build of the same version with an older rule (an entry with any phase left to systemd) was replaced before these rows and never installed.

Not tested: real hardware; other desktops' sessions; a second user's session.
