# UNITY-20261229-016: LightDM can take 90 s to stop at the login screen

Status: published 2027-01-01. lightdm 1.32.0-6ubuntu4+unity5 (`213bdab`).

Shutting down or restarting from the login screen sometimes waited for 90 s.

## Cause

1. When the service is stopped, systemd ends LightDM and the process that waits
   for the password at the same time.
2. If that process ends before LightDM has seen its own signal, LightDM tells
   the login screen that the question is over.
3. LightDM begins to stop: it goes once through its sessions and ends them.
4. The login screen is still there for a moment and asks again for the same
   user. LightDM starts a new process for that question.
5. Nobody ends this one. LightDM waits for it until systemd kills both after
   90 s.

## How often

It is a race. In the log of one day with many stops, 1 of 34 with a question
open at the login screen was lost (`gate/rate-day.txt`); 30 stops in a row made for counting were not.
Four real restarts 2 to 10 s after a log-out took 0.2 to 0.4 s (`gate/restarts.txt`).
In the forced order (`tests/force.sh`: the waiting process gets its signal a
moment earlier) 3 of 3 took 90 s (`gate/force-before.txt`).

## Change

`debian/patches/0013-seat-start-no-session-for-a-greeter-while-stopping.patch`:
a seat that stops takes no new session from a login screen. Three checks in
`src/seat.c`. The login screen gets the answer it already knows for an unknown
user; no process is started. Other ways to a new session during a stop were not
changed.

[ubuntu/lightdm issue 484](https://github.com/ubuntu/lightdm/issues/484) has the
same 90 s from another cause (repaired here in +unity1, patch 0009).

Not repaired in newer versions: the `main` branch of LightDM (1.33.1 is its
newest release) has the same `greeter_create_session_cb()` (read 2026-12-30).

## Tests

`gate/target-test.txt`: in the forced order 14 of 14 stops took 0.1 s, 10 of them
with the late question. Records in `gate/rows.txt`.

LightDM's own test suite does not run in the package build (`debian/rules`, as in
Ubuntu). Run apart with `tests/suite.sh`: 286 of 286 pass before and after the
change. The sockets of its two buses had to be moved out of `/tmp` for the run,
because the suite redirects paths there.
