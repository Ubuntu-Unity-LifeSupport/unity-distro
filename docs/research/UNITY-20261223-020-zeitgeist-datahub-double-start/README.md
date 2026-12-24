# UNITY-20261223-020: the datahub's autostart unit fails after a third of the logins

Package: unity-session 49.4+unity15 (on the published +unity14).

## Defect

After about a third of the logins `systemctl --user --failed` lists
`app-zeitgeist\x2ddatahub@autostart.service`: 79 of 204 starts on one test
machine, 22 of 80 on the other. Activity logging itself works; the failed
unit is what a user can see.

Two things start zeitgeist-datahub. Its autostart entry starts one, and that
datahub's first call starts zeitgeist's daemon over D-Bus; the daemon, once it
owns its bus name, starts a second datahub itself. Both ask for the name
`org.gnome.zeitgeist.datahub`, and the one that comes second exits with
status 1. When that is the autostart one, its unit is failed; when it is the
daemon's, only a warning is logged (123 against 75 warnings on the first
machine since 19 December). One more warning, of 19 December, came from a
datahub inside the session manager's unit; most likely from that day's tests
of UNITY-20261202-005, in which the session manager started autostart
entries (not from a file). The counts are from the machines' journals, read
on 24 December before this change was tested; the failures count the whole
journal since September, the warnings only the time since 19 December.

Known since 2015 (LP #1463332, Debian #912283) and not fixed in zeitgeist
upstream, Debian or Ubuntu. We do not carry zeitgeist.

## Change

- A drop-in for `zeitgeist.service` runs the daemon with `--no-datahub`.
  The autostart entry stays the only launcher. It has to stay: in all 200
  starts of the daemon seen on the test machine, the autostart datahub was
  what started it, so without the entry nothing would be logged after a
  login.
- zeitgeist-datahub joins the autostart entries that unity-session restarts
  on failure, so a crashed datahub comes back. A datahub that loses the
  name (status 1) is not retried.

The result is the state that most logins already had: the autostart datahub
alone, with a daemon that it started.

Read wrongly at first, then by the code and measured: a datahub does not
exit when the daemon goes away (its handler for that listens for a property
name that does not exist). It stays, follows the daemon's next instance and
keeps logging; that is shown by the tests.

For users:

- Both parts take effect at the next login.
- After the upgrade, in a session that was already running: logging goes on.
  It stops only where that session's datahub was the daemon's own one and
  zeitgeist's daemon is restarted after systemd's user manager has reloaded
  its units; then there is no datahub until the next login. Logging out and
  in settles it.
- Someone who has hidden or disabled the datahub's autostart entry gets no
  datahub at all; before, the daemon still started its own (by the code, not
  tested).
- The drop-in applies to every desktop on a machine with unity-session.
  Desktops that run autostart entries start the datahub that way; a session
  that runs none would have the daemon without a datahub. Other desktops are
  not installed on the test machines (read, not tested).
- An administrator's own `ExecStart` for zeitgeist.service in a drop-in that
  sorts before `50-unity-session-no-datahub.conf` is replaced by ours; one
  that sorts after it (systemd's `override.conf`) wins. The `ExecStart` of an
  administrator's own unit file in /etc is replaced as well.
- A datahub ended on purpose (SIGTERM) is not started again, as before.

## The copied command line

A drop-in cannot add an argument, so it repeats the daemon's packaged
`ExecStart=/usr/bin/zeitgeist-daemon` (zeitgeist-core 1.0.4-5ubuntu6); the
daemon has no environment variable or configuration key for this. If Ubuntu
changes that line, ours keeps the old one until our next release. Guards:
`scripts/smoke.sh` compares the two on a test machine ("command lines
replaced by drop-ins"), and docs/TESTING.md asks for that comparison after
every Ubuntu update that touches zeitgeist.

## Not changed

- The daemon's hang at logout (UNITY-20261215-011: once in 283 stops in both
  machines' journals, on 24 December 05:25 UTC, before this change).
- The lock fallback's 1.5 s wait for another sender's greeter (+unity14) was
  measured on this occasion: the VT changes 0.10 to 0.24 s after a lock
  request on a quiet machine and 0.13 to 0.56 s under disk load. Left as it
  is.

## Tests

On target; gate/target-test.txt. A logged event is counted like this: a new
file is added to the recent-files list by a tool that does not talk to
zeitgeist; the file has no event before and one after, and the bus shows the
insert coming from the owner of the datahub's name.

## Publication

- Source: commits 9db8d05, a2c6cb5 and 8e5a28f on
  Ubuntu-Unity-LifeSupport/unity-session branch a/UNITY-20261223-020, on the
  published +unity14 7b250e7. a2c6cb5 had written the new changelog entry in
  place of the file; 8e5a28f restores the history under it. The package was
  built from 8e5a28f.
- Build: build/ (chroot snapshot 20261218T000000Z).
- Repository: database backup
  `~/backups/UNITY-20261223-020-20261224T074707Z` (list sha256
  ad2f90001f2e7f10023e90d79327e89df166f4e03f4515579fd5351368c5d353),
  snapshot `unity-resolute-20261223-020`. Against the live
  `unity-resolute-20261223-001` it adds unity-session +unity15 (source and
  one binary package) and removes nothing (gate/snapshot-diff.txt). The
  files in the pool have the sha256 values of the manifest
  (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json).
