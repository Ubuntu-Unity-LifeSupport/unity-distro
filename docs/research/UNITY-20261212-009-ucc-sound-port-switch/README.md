# UNITY-20261212-009: unity-control-center Sound panel and PipeWire port changes (PR #1)

Review and packaging of the external pull request
[Ubuntu-Unity-LifeSupport/unity-control-center#1](https://github.com/Ubuntu-Unity-LifeSupport/unity-control-center/pull/1)
by Aleksandr Gusarov (sanchox), opened 2026-11-07, for unity-control-center 15.04.0+23.04.20230220-0ubuntu13+unity3.

## Problem

With PipeWire 1.6, a Bluetooth sink keeps its index when the card profile changes and only its port changes; PipeWire
can also create a sink without ports and send them in a later update. The Sound panel's bundled libgvc copy reads the
ports only for a new stream, so `gvc_mixer_stream_get_port()` reaches `g_assert_not_reached()`
(`panels/sound/gvc-mixer-stream.c:492`) and the panel aborts. PipeWire users are the affected group. Our test machine
runs PulseAudio 17 (the Unity default here) and has no Bluetooth; the change must be harmless under PulseAudio.

Our bundled libgvc is the 2012 "Initial import" of GNOME's libgnome-volume-control (9b6e671) plus about 19 lines of
Unity changes.

## Existing fix

- No newer unity-control-center carries a fix: Ubuntu's 0ubuntu14-16 (later series) are rebuilds; the package is not in
  Debian; the upstream `ubuntu/devel` branch (gitlab.com/ubuntu-unity/unity/unity-control-center) still has the
  assertion. Launchpad: LP #2175446 (New).
- GNOME fixed the same crash in libgnome-volume-control (MR !31 and !33; Ubuntu LP #2137545, Fix Released in resolute
  for gnome-shell, gnome-control-center, gnome-settings-daemon). Cinnamon (cinnamon-desktop 6.8.0) and Budgie
  (budgie-desktop 10.10.2) fixed their bundled copies by re-syncing from upstream.

## The pull request

Two commits on our `unity/resolute` (ef8324f, published +unity2): 624fa5d (code) and e6c0a5b (changelog). It backports
libgnome-volume-control 806b8e2, 3b78fc4, 02419f8 (a missing port is allowed, the port list is refreshed on every sink
and source update), b9d0b12, 3e68238 (devices are matched again for an existing stream; a portless device is made
once), 8bf60ee, d2442f4 (the stream is reset on the card's other Bluetooth devices) and 3984af0 (a Bluetooth stream
that loses all ports is cleared from the devices), plus guards of its own.

Checked against a clone of libgnome-volume-control: all eight commits exist and are ported equivalently, adapted to the
old code. Not named in the commit message: three NULL-port checks (`lookup_device_from_stream`, `change_output`,
`change_input`). The upstream prerequisites 10a3c0a (devices for card ports that arrive later), 82fed08 and c5ab603 are
not in our copy.

## Design Challenger

Round 1 (2026-12-12): REVISE.
- The abort is fixed; all five callers of `gvc_mixer_stream_get_port` handle NULL.
- X1, regression: a portless Bluetooth sink on a portless Bluetooth card was bound to the card's device on ef8324f;
  with the PR, `sync_devices()` clears it and returns (3984af0 without 10a3c0a): no device, no active output.
- The emit guard of the PR is incomplete: `set_default_source`, both emits in `change_output` and
  `on_default_source_port_notify` can emit active-input/output-update with no device (CRITICALs, an id-0 emit).
- Decision: take the author's commits unchanged and add one commit of ours with the X1 fix and the guards; a full
  libgvc re-sync is a separate backlog item.

Round 2 (2026-12-12): the first version of our X1 fix cleared the stream again on the next update of the same sink
(case X1b); corrected to "clear only when the card is unknown or has ports". The guards approved as written. APPROVE
once X1b passes on target, which it does (below). The changelog trailer of the release is ours, in UTC, with the
author credited under his name.

## Our commits (package branch `a/UNITY-20261212-009`)

- 624fa5d, e6c0a5b: the author's, unchanged.
- 06687df: `sync_devices()` clears a portless Bluetooth stream from the devices only when its card is unknown or has
  ports, so a portless Bluetooth sink on a portless card stays on the card's device; `set_default_source()`,
  `change_output()` and `on_default_source_port_notify()` emit the active device only when there is one (the debug
  line of `on_default_source_port_notify()`, which read the description of a NULL device, is removed), and
  `change_output()` looks up the old default sink only when there is one.
- 3d86c16: changelog, the author's entry kept under `[ Aleksandr Gusarov ]`, ours added under
  `[ Ubuntu Unity Life Support ]`.

## Reproduction and tests (target-desktop, synthetic)

The author's GTest harness (`panels/sound/test-port-switch/test-port-switch.c` on his branch `port-switch-harness`,
3f21fb4) feeds `gvc-mixer-control.c` with synthetic PulseAudio card and sink data; no sound server and no device.
[`harness/dc-tests.c`](harness/dc-tests.c) is that file with the Design Challenger's cases added (X1, X1b, X2, X3, X3b,
X4, X4b, X5, X6); [`harness/run.sh`](harness/run.sh) builds both against a source tree and runs them with fatal
CRITICALs. Built on target-desktop (gcc 15.2, GLib 2.88, libpulse 17.0); libpulse-dev and pkg-config were installed for
the runs and purged afterwards. Records: [`runs/`](runs/) (run 3 is the final one; its tree "fu" is the PR tree with the follow-up hunks, byte-identical
to 06687df, run before that commit was made).

| Tree | Author's 7 cases | X1 | X1b | X2 | X3 | X3b | X4 | X4b | X5 | X6 |
|---|---|---|---|---|---|---|---|---|---|---|
| ef8324f (+unity2) | 5 fail (2 abort at :492) | ok | ok | fail | fail | fail | ok | ok | ok | ok |
| PR | 7 ok | fail | fail | fail | fail | ok | ok | fail | ok | ok |
| PR + 06687df | 7 ok | ok | ok | fail | ok | ok | ok | fail | ok | ok |

X5 (a PulseAudio-style Bluetooth profile switch: sink removed and created again) and X6 (50 identical updates of a wired
sink, then an HDMI profile switch with a new sink index) pass on every tree.

## Known gaps

- X2: a Bluetooth card without ports whose sink gets ports later has no device ("Failed to match stream"); needs
  upstream 10a3c0a. No abort; on ef8324f the same sequence fails on a CRITICAL.
- X4b: a Bluetooth sink with two ports where the active one is not the last: no active device is highlighted. Passes on
  ef8324f, so a regression against our base, only for two-port Bluetooth sinks, from 8bf60ee/d2442f4 (upstream behaves
  the same). Bluetooth sinks of
  PulseAudio 17 and PipeWire have one port per direction (from their sources; not measured, no Bluetooth on target).
  No crash, no CRITICAL with 06687df.
- The bundled libgvc is 13 years behind upstream; a full re-sync is UNITY-20261212-013, which also covers X2 and X4b.

## Packaging

- Version 15.04.0+23.04.20230220-0ubuntu13+unity3: after +unity2, before Ubuntu's 0ubuntu14.
- Source format 1.0. Ubuntu's 0ubuntu13 source is a single tarball (no orig); +unity2 was published as binaries only,
  so this is our first source upload of unity-control-center.

## Build

`sbuild` PASS in the 20261210T000000Z chroot with `--task-id UNITY-20261212-009`, source commit 3d86c16
([`build/`](build/)). dpkg-source builds it as format 1.0 native, as Ubuntu's 0ubuntu13, with the warning "native
package version may not have a revision". Lintian: one error, `malformed-debian-changelog-version ... (for native)`,
and `odd-historical-debian-changelog-version` for +unity2; both come from a native source with a Debian revision, which
is how Ubuntu ships this package. The other warnings (long file names, gnome-common, appdata location, soname) are not
from this change. Ubuntu's own 0ubuntu13 source gives the same error and `odd-historical-debian-changelog-version`
(`build/lintian-ubuntu-0ubuntu13-source.txt`, lintian 2.129.0ubuntu2.1 on builder; our build's lintian in the chroot
was 2.129.0ubuntu2.2). dpkg-source also warns that there
is no `XSBC-Original-Maintainer` field, as for Ubuntu's `.dsc`.

## Sound panel under PulseAudio (target-desktop, built debs)

[`pulseaudio/pa-panel-check.sh`](pulseaudio/pa-panel-check.sh) opens `unity-control-center sound` in the running Unity
session and, while it is open, switches the sink and source ports, changes the volume, loads and unloads a null sink
and a cardless remap sink, moves the default sink, switches card profiles and restarts PulseAudio. PulseAudio 17.0,
analog card of the VM (two output ports, five input ports). Idle lock switched off for the runs (`idle-delay` 0, set
back to 300 afterwards); the first attempt ran while the session had locked itself and is not used.

| Run | +unity2 (live) | +unity3 (this build) |
|---|---|---|
| all profiles, `G_DEBUG=fatal-criticals` (`pa-panel-unity*-fatal.txt`) | abort (SIGABRT) at the third card profile switch (to `output:analog-stereo+input:analog-stereo`): CRITICAL `gvc_mixer_card_get_index: assertion 'GVC_IS_MIXER_CARD (card)'` | no CRITICAL; SIGSEGV at the fourth switch (to `output:analog-surround-21`), below |
| all profiles, no G_DEBUG (`pa-panel-unity*-nofatal.txt`) | 6 of those CRITICALs, then SIGSEGV at the switch to `output:analog-surround-21` | SIGSEGV at the same step, no CRITICAL before it |
| profiles that keep the input, then PulseAudio restart (`pa-panel-unity*-duplex.txt`) | survives; 16 of those CRITICALs, 1 `g_object_set_data` CRITICAL | survives; 1 `g_object_set_data` CRITICAL |

Records: `pulseaudio/pa-panel-*.txt`, each with its `G_DEBUG` line, all from the published script. The panel log of a run
is summed over the whole run (`uniq -c`), so messages are not tied to steps; the three messages ("Unable to find stream for bar", "couldn't find a stream from the supposed active input/output") appear in every
run on both versions. The panel survived the port, volume, null-sink, remap-sink and default-sink steps on both
versions.

The SIGSEGV is not from this change: +unity2 crashes at the same step, the second switch to a profile without input (the
first, to `output:analog-stereo`, did not crash), with the same `g_object_set_data` <- libsound <- signal frames
(`pulseaudio/segv-stacks.txt`: blocks 1-2 are +unity2 and +unity3 without symbols; the last block is the +unity3 core
with this build's dbgsym). Symbolized: `stop_monitor_stream_for_source()` (`panels/sound/gvc-mixer-dialog.c:415`) from
`active_input_update()` (`:802`), reached from `update_server()` / `_set_default_source()`. The dialog keeps the input
stream on the level bar with `g_object_set_data()` without a reference; when a profile without input removes the
source, it later calls `g_object_set_data()` on the freed stream. Separate task UNITY-20261212-014
(`gvc-mixer-dialog.c`, not touched by this task).

## Verifier

2026-12-12: round 1 **FAIL** on the card (a PulseAudio table cell not supported by its record; the fatal-criticals runs
without a recorded G_DEBUG value); commits, follow-up, changelog, build and harness checked out. After the runs were
redone with the published script and the card corrected, round 2 **PASS**, REVIEWED.

## Gate (`gate/`)

- aptly db backup: `/home/claude/backups/UNITY-20261212-009-20261212T100002Z`, list sha256
  `9da34f358e4dc390005704d7fb02c6f0e2729d12896dec512b65c64d97f48169`.
- Added to `unity-resolute`: the `.dsc` with its tarball, five `.deb` and two `.ddeb`; every pool file equals the
  manifest's sha256.
- Snapshot `unity-resolute-20261212-009`; diff against the live `unity-resolute-20261212-008`: only the seven records of
  this build added (`snapshot-diff.txt`).
- Version safety: SAFE (`version-safety.json`).
- Peer notice: B's ACK (`peer-ack.txt`).

## Published

unity-control-center +unity3 published 2026-12-12 10:05:53Z (snapshot `unity-resolute-20261212-009`), after one stop at
the signer console for the two new dbgsym package names. Served debs equal the build; upgrade from the live repository
on target and the Sound panel run as before the publication (`gate/target-verification.txt`).
