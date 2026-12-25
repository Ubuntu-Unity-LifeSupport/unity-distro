# UNITY-20261225-001: a daily, report-only base check, and how far upstream is carried

A tool change, no package. Follows UNITY-20261222-005 and UNITY-20261224-006.

## Why

Two upstream releases of the X server with security fixes (7 October and
10 November 2026) went unnoticed until 24 December: the existing watch
looks for Ubuntu uploads of xorg-server, and for that package we are ahead
of Ubuntu and depend on upstream. `scripts/security_base_check.py --debian`
shows such a gap, but only when someone runs it, and after the fix it would
have gone on naming xorg-server, because our base version stays 21.1.22
while we carry upstream up to 21.1.26.

## Change

- `docs/apt/carried-upstream.json`: per source, the upstream version we
  carry up to and the version of ours it was written for. `--debian`
  compares Debian unstable with it: level is silent, Debian ahead is
  `DEBIAN-NEWER`. The entry is believed only for the base it was written
  for; otherwise it is `STALE-CARRIED` and not used.
- `--alert`: each row that needs a person is raised once as a coordinator
  alert (scripts/alerts.py), keyed by source, state and the other side's
  newest version. Three runs in a row that end with exit status 2 raise
  `base-check-failing`. Nothing else is done; without `--alert` nothing is
  written.
- `docs/apt/base-check.service` and `base-check.timer`: systemd user units
  for the builder, once a day. Installed by hand after the merge
  (docs/TESTING.md).
- A crash of the script is exit status 2, not 1, so that the timer cannot
  take it for "something moved".
- docs/ENGINEERING-PROCESS.md: a release that carries upstream commits
  beyond its base updates the file; its verifier checks the entry.

## What it does not do

It sees an upstream release when Debian has packaged it, not before. It
does not look at a source Debian has removed. It trusts an entry for later
versions of ours on the same base. It judges nothing: an alert says where
to read.

## Tests

37 tests without network (scripts/tests/test_security_base_check.py). A
live run against the archives on 2026-12-25 with a temporary alert file:
three alerts (lightdm, cinnamon-session, ayatana-indicator-messages, all
answered in the UNITY-20261222-005 card), none for xorg-server, and no
second line on a repeat.
