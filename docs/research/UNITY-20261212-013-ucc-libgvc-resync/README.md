# UNITY-20261212-013: Sound panel - re-sync the bundled libgvc with libgnome-volume-control 0a4eda0

unity-control-center 15.04.0+23.04.20230220-0ubuntu13+unity5, on our published +unity4 (UNITY-20261212-014).

## Problem

The Sound panel bundles libgvc (`panels/sound/gvc-*`), a 2012 copy of GNOME's libgnome-volume-control. UNITY-20261212-009
backported eight upstream commits into it (806b8e2, 3b78fc4, 02419f8, b9d0b12, 3e68238, 8bf60ee, d2442f4, 3984af0) and
added follow-ups of its own, and still lacks others, for example 10a3c0a (UI devices for card ports that arrive in a
later card update). In the synthetic harness of -009 this shows as case X2r below: a Bluetooth card whose output port
arrives in a later update has no output device on +unity4.

## Decision

Carry the upstream library instead of more backports ([DECISIONS](../../DECISIONS.md), 2026-12-12). The revision is
0a4eda0: resolute's gnome-shell 50.1 and gnome-control-center 50.3 bundle d2442f4, and 0a4eda0 adds one commit
("mixer-control: Populate source state field"). Details and the forks that did the same (Cinnamon, Budgie):
[`upstream-revision.md`](upstream-revision.md). The API comparison and every caller of the library in the panel:
[`inventory.md`](inventory.md).

## Change

On package branch `a/UNITY-20261212-013` (on +unity4 `ce0be5d`):

| Commit | Change |
|---|---|
| `cadbaf9` | the 20 library files (`gvc-channel-map`, `gvc-mixer-card`, `-control`, `-event-role`, `-sink`, `-sink-input`, `-source`, `-source-output`, `-stream`, `-ui-device`, private headers, `gvc-pulseaudio-fake.h`) verbatim from 0a4eda0; `panels/sound/Makefile.am` generates `gvc-enum-types.{c,h}` with glib-mkenums (as upstream's meson build does), as `nodist_` sources |
| `32666b3` | `on_default_source_port_notify()` and `_set_default_sink()` emit `active-input-update` / `active-output-update` only when the stream has a UI device (upstream's `_set_default_source()` already checks); without it a stream with no device raises a CRITICAL in `gvc_mixer_ui_device_get_id()` |
| `9a1d128` | `gvc-channel-bar.c` (panel code; upstream dropped the channel bar) takes its slider maxima as `PA_VOLUME_NORM` and `PA_VOLUME_UI_MAX`; it called `gvc_mixer_control_get_vol_max_norm/amplified()` with a NULL control, which upstream now answers with 0 |
| `22754c6` | changelog 0ubuntu13+unity5 |

The whole delta against upstream: [`delta-vs-upstream.diff`](delta-vs-upstream.diff) (two hunks in
`gvc-mixer-control.c`, `Makefile.am`, `gvc-channel-bar.c`). `HAVE_ALSA` stays undefined, so upstream's headset port
chooser is not built (no handler for it in the panel). Every Ubuntu and Unity change in the old copy is upstream
(inventory section 3) except two icon names: the "System Sounds" stream and the panel's PulseAudio client used
"unity-sound-panel" and now use upstream's values ("audio-x-generic", "multimedia-volume-control").

Not carried: the +unity3 change that kept a portless Bluetooth sink on its portless card's device (`06687df`, first
hunk). See known gaps.

## Build

`sbuild` PASS in the 20261210T000000Z chroot with `--task-id UNITY-20261212-013` ([`build/`](build/)), from a clean
tree (srcdir and build directory differ; the glib-mkenums rules ran). The source tarball holds no `gvc-enum-types` file.
Compiler warnings in the library files: 0 (10 with the old copy); the remaining warnings of `panels/sound` are GTK
deprecations in the panel's own files. Lintian as for +unity4: `malformed-debian-changelog-version (for native)`, as on
Ubuntu's own 0ubuntu13 source.

## Tests on target with the built debs (records in [`runs/`](runs/))

target-desktop, PulseAudio 17.0 (pipewire-pulse is not installed). The built `unity-control-center`,
`libunity-control-center1` and both dbgsym packages were installed over the live +unity4 (`runs/install-unity5.txt`,
sha256 there). The session was unlocked at the start of every run (`Active=yes LockedHint=no` in each record).

| Run | Result |
|---|---|
| UNITY-20261212-014 reproduction (`repro.sh` of that card; profile switches that remove and restore the input) (`unity5-repro.txt`) | no crash; panel running 20 s after the last step |
| the full UNITY-20261212-009 sequence (`pa-panel-check.sh` of that card: ports, volume, null and remap sinks, default sinks, source ports, all profiles including `off`, PulseAudio restart), without G_DEBUG and with `G_DEBUG=fatal-criticals` (`unity5-full-nofatal.txt`, `unity5-full-fatal.txt`) | panel running at the end, no crash file, no CRITICAL; warnings: the same four kinds as on +unity4 (`active_*_update - couldn't find a stream` 2 each instead of 1, `pa_stream_disconnect failed, res = -15` 3, `Unable to find stream for bar '(null)'` 1) |
| manual UI check, Output tab: a null sink added; each row clicked in turn (both ports of the analog sink, the null sink, and back) (`ui-output.txt`) | each click sets the default sink and port shown by `pactl`; panel running; no CRITICAL or WARNING in its journal |
| manual UI check, Input tab: a null source added; microphone 1, null source, line in, video rows clicked (`ui-input.txt`) | each click sets the default source and port; no CRITICAL or WARNING |
| slider ranges: output slider End, "Allow louder than 100%" on and End, off again; input slider End; the same steps on +unity5 and, after reinstalling the live +unity4, on +unity4 (`ui-sliders-unity5.txt`, `ui-sliders-unity4.txt`) | identical on both: output 100 %, amplified 153 %, input 153 %; switching "Allow louder" off leaves the volume at 153 % on both |

The UI steps are scripted with xdotool (`runs/ui-out.sh`, `ui-in.sh`, `ui-slider-parity.sh`; xdotool installed for the
check and purged afterwards); the screenshots taken during the check were looked at and not kept. The "Home" step of the output check set the volume to 0 % and left the sink muted (not compared with +unity4); volume and mute were set
back afterwards. After the tests the live +unity4 was reinstalled from the repository (debs with the published sha256),
the test packages purged and the idle lock set back to 300 s (`runs/target-after-cleanup.txt`).

### Synthetic harness

[`harness/`](harness/): sanchox's `test-port-switch.c` (3f21fb4, with a proplist added to the synthetic card ports,
which the upstream library reads) and `dc-tests.c` with the Design Challenger cases of -009 and of this task, built
against the library of a tree and run with fatal CRITICALs (`run.sh`, `mkenums.sh`). Built on target (gcc 15.2,
GLib 2.88, libpulse 17.0); libpulse-dev and pkg-config were installed for the run and purged afterwards. Record:
`runs/harness-unity5.txt` ("final" = the +unity5 source tarball, "live" = +unity4).

| Case | +unity5 | +unity4 |
|---|---|---|
| author's 7 cases | ok | ok |
| X1, X1b: portless Bluetooth card, portless sink | fail | ok |
| X2: portless card, the sink gets ports later | fail | fail |
| X2r: the card update brings the port, then the sink (as PulseAudio and PipeWire send it); exactly one device, the port's | ok | fail |
| X3, X3b, X4, X5, X6 | ok | ok |
| X4b: Bluetooth sink with two ports, the second active | fail | fail |
| X4c: as X4b with the card's active profile owning that port | fail | fail |
| X4d: the HFP sink with only its own port | ok | ok |

The failures are the harness's assertions (no device bound, no active row); none is a CRITICAL or an abort.

## Known gaps

- A Bluetooth stream without ports on a card without ports gets no device row (X1, X1b, X2). This is upstream's
  behaviour and a regression against +unity4, which shows it. No PulseAudio 17 or PipeWire trace of such a card exists;
  the case is known only from the synthetic harness.
- A Bluetooth sink with two ports and the second one active gets no active row (X4b, X4c). Same on +unity4 and +unity3
  (UNITY-20261212-009 known gaps); passed on +unity2. A sink with only its own port (X4d) works.
- Upstream `gvc_mixer_control_change_output()` and `change_input()` read the active port's name without checking that
  the stream has an active port (`gvc-mixer-control.c` :620 and :690).
- PipeWire is not tested (no PipeWire target); real Bluetooth devices are not tested (no Bluetooth on target).
- The two icon names above now follow upstream.
- Carried from UNITY-20261212-014: the input volume bar keeps a stream pointer without a reference; not reproduced.

## Design Challenger

2026-12-12, round 1: REVISE, only on a fix of ours for the portless Bluetooth case (it left a device without card and
stream that nothing removed); that fix is not part of this change. Round 2: APPROVE for the re-sync with the three
deltas above, with the conditions: known gaps recorded as facts, the -009 sequence and the -014 reproduction rerun on
the final build, a manual UI check by clicking, a clean sbuild without the generated files in the source package.

## Verifier

Pending.
