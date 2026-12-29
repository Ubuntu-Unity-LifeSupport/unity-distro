# UNITY-20261229-007: the clock in the panel shows UTC

Status: published 2026-12-29, indicator-datetime
15.10+21.04.20210304-0ubuntu6+unity4 (`7c6418c`); check of the published
package: `gate/target-verification.txt`.

Found on our test machine: soon after a login the panel said 15:08 when it was
17:08 (`gate/first-seen-170843.png`). A clock that is wrong by whole hours is believed.

## Cause

- The service starts with the time zone "Etc/Utc" and asks systemd-timedated
  for the right one. So UTC was shown first at every start, for 40 to 50 ms on
  a warm machine (looked at 3 times, every 20 ms).
- systemd-timedated ends itself after about 30 s without work. If it did so
  between the service's look for it and the answer, the zone was never
  received: `on_timedate1_vanished()` and a failed call only wrote a line.
  Nobody asked again, and the clock stayed on UTC. One such clock was watched
  for two minutes; it became right as soon as something else asked timedated.
- When the request that starts timedated comes a few milliseconds before
  systemd has finished ending the old one, that start is lost and the bus
  gives up after 25 s.

How often this happens by itself is not known. It needs a login shortly after
something else has used timedated; at a cold start of the test machine
timedated had ended itself 20 s before the clock started.

## Change

`src/timezone-timedated.cpp`:

- start with the system's own time zone (GLib's local zone: TZ, /etc/localtime,
  /etc/timezone; "UTC" if there is none);
- as long as timedated has not answered, ask again when it goes away or the
  call fails, three times at most and once for each time it goes away. After
  an answer nothing is asked when it goes away, or it would be kept running.

timedated's answer and its changes win as before, also over a TZ of the
session. With no timedated at all the clock now shows the system's zone.

Tried with a small GLib program: TZ as "Europe/Kyiv", ":Europe/Kyiv", a path
and full POSIX rules gives the right time; "EET-2EEST" without rules and a
wrong name give UTC. /etc/localtime as a plain file: the name comes from
/etc/timezone, without that UTC.

Not found elsewhere: Ayatana's indicator-datetime has the same code (branch
main, read 2026-12-29). LP #1946595 "clock occasionally shows UTC" may be the
same; only its title was read.

## Tests

Unit tests (`tests/test-timezone-timedated.cpp`), run by the package build:

- a timedated that leaves without an answer the first time
  (`tests/timedated-that-leaves.py`, started by the test bus);
- without a timedated the zone is the system's, at once.

With the old source both fail and the other 28 test programs pass
(`gate/old-source-new-tests.txt`). The first of them ends there at the warning
for the call without an answer, before it looks at the zone.

Not covered by a unit test: timedated going away while no call to it is out.
A failed call is not repeated when the bus says that there is no such service.

On the test machine, 2026-12-29 (`gate/rows.txt`). In the restart rows the
indicator is restarted and timedated's process ended 10 to 80 ms later, every
2 ms (`tests/tzfine.sh`, 36 restarts a pass); the label is read 2.5 s after
that.

| | +unity3 | retry only (first build) | +unity4 |
|---|---|---|---|
| wrong clock after a restart | 15 of 144 | 1 of 72 | 0 of 144 |
| a wrong clock lasts | until something else asks timedated; watched for 2 minutes | about 28 s (2 looked at) | - |
| first label after a start | UTC, 3 of 3 | - | right, 3 of 3 |
| zone changed to Tokyo, New York, back | - | - | follows |
| the same after timedated had ended itself | - | - | follows |
| timedated masked | - | - | right, one warning in the journal |
| ordinary login | - | - | right |
| first label after a cold start | right, 1 of 1 looked at | - | right, 1 of 1 looked at |

At the cold starts the label was read about every 50 ms
(`tests/labelwatch.py`), so UTC shown for 40 to 50 ms could be missed there.
Only complete passes are counted. "Connection timed out" in some of them is a
message of the `timedatectl` call in the test script, not of the clock; most
likely the lost start described above.

## Release

Snapshot `unity-resolute-20261229-007-r2`. The first snapshot of this task left
the debug package out; it was dropped unpublished and made again
(ENGINEERING-PROCESS section 6, step 5). Database backup before the second
pass: `UNITY-20261229-007-20261229T183452Z`, list sha256
`908670d3e61026980be46eba2433597f2b7739e43da5deda411a166fca85b3ee`.
