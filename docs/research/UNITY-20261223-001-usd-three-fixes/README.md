# UNITY-20261223-001: three defects of the settings daemon

Package: unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu7+unity20 (on
the published +unity19). The three come from a survey of fixes that others
proposed for Unity 7 and nobody merged.

None of them is fixed in any unity-settings-daemon: not in Ubuntu's later
series (26.10.2ubuntu changes packaging only), not on
gitlab.com/ubuntu-unity/unity/unity-settings-daemon (ubuntu/devel 216f054),
and the package is not in Debian (looked at the sources on 2026-12-23). The
three Launchpad reports were "New" on that day.

## 1. The daemon aborts when a touchscreen cannot be mapped (LP #2178576)

On a laptop with a touchscreen the xrandr plugin runs
`/usr/bin/xinput --map-to-output` at its start and on every display change.
When the program could not be started, for example because xinput is not
installed, the plugin called `g_error()`, which aborts the whole daemon:
media keys, power handling and the settings for applications go with it.
Our package did not depend on xinput, and the `ubuntu-unity-desktop`
metapackage does not pull it in; a default installation has it through the
`xorg` metapackage.

Change, our own (commit 64ac615):

- A program that cannot be started is a warning with the reason.
- A kill of the mapping program that fails is a warning too; it was the same
  abort. Found by reading; whether it can fail in the running daemon was not
  established. Once the kill timer has fired its id is cleared, which ends a
  GLib critical about a source that is gone.
- A retry that fires after the plugin was stopped is dropped. Found by
  reading and then shown by the new test: without the check the retry runs
  into the cleared screen.
- The package recommends xinput. A system installed without recommended
  packages has no touchscreen mapping, and the journal gets a warning at
  the plugin's start and at each display change.

The mapping itself is Ubuntu's own code of 2014; gnome-settings-daemon never
called xinput, so there is no upstream change to take.

## 2. The daemon aborts when a sound stream's active port is missing (LP #2175446)

With PipeWire a Bluetooth headset keeps its sink when the profile changes
and changes only its ports. The daemon's copy of libgnome-volume-control
(2014) reads the ports once, then cannot find the active one and ends in
`g_assert_not_reached()`. We fixed the same defect in the control center
(UNITY-20261212-009, -013).

Change:

- Commit a30c584 is merge request 4 of
  gitlab.com/ubuntu-unity/unity/unity-settings-daemon by Stéphane Colin
  (2026-11-21, closed unmerged there), taken unchanged with him as author. It
  removes the assertion, as libgnome-volume-control 806b8e2 does, and guards
  three callers. By the merge request, he tested it with a Bluetooth headset
  and PipeWire 1.4.11 on Ubuntu 22.04 with that release's package, not on a
  newer release; we could not test it at all.
- Commit 5187af8, ours: a stream whose port is missing matches no device (in
  the commit above it matched a device without ports, and a debug line then
  read the missing port; found by reading, shown by the new test, no way to
  reach it from a sound server found). The default source and the volume
  bubble handle a stream without a device.

Not done: the library is not replaced by the current upstream one, as it was
in the control center. The daemon uses it only for the volume keys. Known
gap: the port list of an existing stream is still not refreshed, so after
such a switch the stream has no device until it is created again; other
places that look the device up then log a GLib critical (no crash), and
devices can keep the number of a stream that is gone. In Unity the volume
bubble never names a device, so little of this is visible.

## 3. A wireless mouse or keyboard never reaches "critical" (LP #2091245)

`engine_get_warning_csr()` tested "below 26 %" first and "below 13 %" in the
else branch. Now "below 13 %" is tested first (commit 6fdb9b4), so the "very
low in power" message can appear. Upstream had the same order from 2011 and
removed the function in 2013 (552d0218) without correcting it.

Which percentages a device reports is not part of this change. A value that
moves around 13 % notifies at each crossing, as it does at 26 %. The
daemon's own icon for a critical mouse or keyboard can now appear, and ranks
above a low laptop battery.

## Tests

Unit tests, new in `make check` and run during the package build:
`test-xrandr-touch` (4 cases), `test-gvc-ports` (4 cases) and the battery
levels in `test-power-stop`. Each change was taken away once; the test for it
then fails (8 variants, 8 failures).

Not run by any test: the place where the plugin calls the mapping, the guard
in the volume bubble, and the library's functions for switching the output
or input, which this package does not call.

On target with the published versions of our other packages: a regression
pass, the same before and after; gate/target-test.txt. The defects themselves
cannot be shown on target: the virtual machine has no touchscreen, no
Bluetooth and no wireless mouse or keyboard.

## Publication

- Source: commits 6fdb9b4, a30c584, 5187af8, 64ac615, afb76a5 on
  Ubuntu-Unity-LifeSupport/unity-settings-daemon branch
  a/UNITY-20261223-001, on the published +unity19 09b428f.
- Build: build/ (chroot snapshot 20261218T000000Z).
- Repository: database backup
  `~/backups/UNITY-20261223-001-20261224T053047Z` (list sha256
  269d08f855a50e3b9c14ffac77072fb4ed7e73b94577f924f00ad07fc7cbb80c),
  snapshot `unity-resolute-20261223-001`. Against the live
  `unity-resolute-20261223-017` it adds unity-settings-daemon +unity20 (source
  and seven binary packages) and removes nothing (gate/snapshot-diff.txt).
  The files in the pool have the sha256 values of the manifest
  (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json).
