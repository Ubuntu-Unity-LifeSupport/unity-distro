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
| `cadbaf9` | the 25 library files of 0a4eda0 (`gvc-channel-map`, `gvc-mixer-card`, `-control`, `-event-role`, `-sink`, `-sink-input`, `-source`, `-source-output`, `-stream`, `-ui-device`, their private headers, `gvc-pulseaudio-fake.h`); 24 are byte-identical to upstream, `gvc-mixer-control.c` differs by the two guards of `32666b3` (20 of the 25 files changed against +unity4); `panels/sound/Makefile.am` generates `gvc-enum-types.{c,h}` with glib-mkenums (as upstream's meson build does), as `nodist_` sources |
| `32666b3` | `on_default_source_port_notify()` and `_set_default_sink()` emit `active-input-update` / `active-output-update` only when the stream has a UI device (upstream's `_set_default_source()` already checks); without it a stream with no device raises a CRITICAL in `gvc_mixer_ui_device_get_id()` |
| `9a1d128` | `gvc-channel-bar.c` (panel code; upstream dropped the channel bar) takes its slider maxima as `PA_VOLUME_NORM` and `PA_VOLUME_UI_MAX`; it called `gvc_mixer_control_get_vol_max_norm/amplified()` with a NULL control, which upstream now answers with 0 |
| `22754c6`, `b0c2fea` | changelog 0ubuntu13+unity5; `b0c2fea` names the upstream revision exactly (d2442f4 plus one commit) |

The whole delta against upstream: [`delta-vs-upstream.diff`](delta-vs-upstream.diff) (two hunks in
`gvc-mixer-control.c`, `Makefile.am`, `gvc-channel-bar.c`). `HAVE_ALSA` stays undefined, so upstream's headset port
chooser is not built (no handler for it in the panel). Every Ubuntu and Unity change in the old copy is upstream
(inventory section 3) except two icon names: the "System Sounds" stream and the panel's PulseAudio client used
"unity-sound-panel" and now use upstream's values ("audio-x-generic", "multimedia-volume-control").

Not carried: the +unity3 change that kept a portless Bluetooth sink on its portless card's device (`06687df`, first
hunk). See known gaps.

## Build

`sbuild` PASS in the 20261210T000000Z chroot with `--task-id UNITY-20261212-013` from b0c2fea ([`build/`](build/)). The
package build is in-tree (`dh_autoreconf`, `./configure`; the glib-mkenums rules ran, sbuild log). The source tarball
holds no `gvc-enum-types` file. Compiler warnings in the library files: 0 (10 with the old copy); the remaining warnings
of `panels/sound` are GTK deprecations in the panel's own files. Lintian as for +unity4: the same E:/W: lines apart from
the version (`malformed-debian-changelog-version (for native)`, as on Ubuntu's own 0ubuntu13 source). The first build,
from 22754c6, differed only in the changelog wording.

Out-of-tree check ([`build/vpath-check/`](build/vpath-check/)): an sbuild of the same source in the same chroot whose
`--starting-build-commands` hook (`hook.sh`, after the build dependencies are installed) copies the source to
`/tmp/vsrc`, runs `autogen.sh` with `NOCONFIGURE=1`, `configure` from the separate directory `/tmp/vb`, then
`make -C shell` and `make -C panels/sound`, and stops the build. Result (`vpath-check-sbuild.log`, the `VPATH` lines):
the mkenums rules generated `gvc-enum-types.{c,h}` in `/tmp/vb/panels/sound`, none in the source directory, and
`libgnomevolumecontrol` (all library files and the generated enum file) was built there. `libsound.so` was not linked:
`make -C shell` fails in this out-of-tree build (`shell/` is not part of this change; the cause was not investigated),
so `../../shell/libunity-control-center.la` is missing.

## Tests on target with the built debs (records in [`runs/`](runs/))

target-desktop, PulseAudio 17.0 (pipewire-pulse is not installed). The debs of the b0c2fea build (`unity-control-center`,
`libunity-control-center1` and both dbgsym packages) were installed over the live +unity4 with `runs/install-check.sh`
(`runs/install-unity5.txt`: sha256 of the files equal to the build, versions, `apt-get check` ok, `dpkg --audit` empty).
The installed binaries are byte-identical to those of the first +unity5 build from 22754c6 (same sha256 of
`/usr/bin/unity-control-center`, `libunity-control-center.so.1.0.0` and `libsound.so`; only the changelog differs).
Every run record that uses the session (repro, full sequences, UI) shows the seat0 session `Active=yes LockedHint=no`
at its start.

| Run | Result |
|---|---|
| UNITY-20261212-014 reproduction (`repro.sh` of that card; profile switches that remove and restore the input) (`unity5-repro.txt`) | no crash; panel running 20 s after the last step |
| the full UNITY-20261212-009 sequence (`pa-panel-check.sh` of that card: ports, volume, null and remap sinks, default sinks, source ports, all profiles including `off`, PulseAudio restart), without G_DEBUG and with `G_DEBUG=fatal-criticals` (`unity5-full-nofatal.txt`, `unity5-full-fatal.txt`) | panel running at the end, no crash file; the fatal-criticals run survived, so no CRITICAL; warnings of the same four kinds as on +unity4 (`active_*_update - couldn't find a stream` 2 each where +unity4 has 1, `pa_stream_disconnect failed, res = -15` 3, `Unable to find stream for bar '(null)'` 1) |
| UI check, Output tab (`ui-out.sh` -> `ui-output.txt`): a null sink added; panel started with `G_DEBUG=fatal-criticals`; each row clicked in turn (both ports of the analog sink, the null sink, and back); slider End, "Allow louder than 100%" and End, off, Home | each click sets the default sink and port shown by `pactl`; panel running throughout; journal at warning priority: the three start-up warnings below, nothing else |
| UI check, Input tab (`ui-in.sh` -> `ui-input.txt`), same panel: a null source added; microphone 1, null source, line in, video rows clicked; input slider End | each click sets the default source and port; no new journal line |
| slider ranges on both versions (`ui-slider-parity.sh` -> `ui-sliders-unity5.txt`, and after reinstalling the live +unity4 from the repository, `ui-sliders-unity4.txt`) | identical: output 100 %, amplified 153 %, input 153 %; switching "Allow louder" off leaves the volume at 153 % on both; the same three start-up warnings on both |

The start-up warnings, the same on +unity4 and +unity5: `Unable to find stream for bar '(null)'`,
`active_input_update - couldn't find a stream from the supposed active input`, and the same for the output. The UI
steps are scripted with xdotool (installed for the check and purged afterwards); screenshots taken during the check were
looked at and not kept. The Home step set the output volume to 0 % and muted the sink; the script set the volume back to
75 % and unmuted it. A first UI run on this build started the panel without G_DEBUG; its journal listed the same three
warnings; it is replaced by the run above. The UI runs on the 22754c6 build filtered the journal for the words
CRITICAL/WARNING, which GLib's journal messages do not contain (Verifier, round 1); they are replaced as well. After the tests (`runs/cleanup-check.sh` -> `runs/target-after-cleanup.txt`): null modules
unloaded, the live +unity4 installed from the repository (the downloaded debs have the published sha256, `dpkg --verify`
clean), the test packages purged (0 left; `apt-get -s autoremove` lists the same six packages as before the tests), the
idle lock back to 300 s, no crash file.

Clock: the target's NTP client had been off since 2026-12-10 and its clock ran behind builder's, by at least 2.5 min
during these runs (the install record says 16:02:33 UTC, after the build that finished at 16:05:02Z on builder) and by
6 min 45 s at 17:57Z. The UTC times printed on target in `runs/` are target clock, not builder time; every duration and
order in the records is unaffected. Time sync was switched on again on 2026-12-12 18:00Z.

### Synthetic harness

[`harness/`](harness/): sanchox's `test-port-switch.c` (3f21fb4, with a proplist added to the synthetic card ports,
which the upstream library reads) and `dc-tests.c` with the Design Challenger cases of -009 and of this task, built
against the library of a tree and run with fatal CRITICALs (`run.sh`, `mkenums.sh`). Built on target (gcc 15.2,
GLib 2.88, libpulse 17.0); libpulse-dev and pkg-config were installed for the run and purged afterwards. Record:
`runs/harness-unity5.txt`: "final" is the extracted source tarball of the b0c2fea build (its sha256 is the first line
of the record), "live" is `panels/sound` of +unity4 `ce0be5d` (file by file equal to the commit).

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

The failures are the harness's assertions (no device bound, no active row); the record has no CRITICAL. Cases X7, X7b
and X8 of the design review tested a device created only by the dropped fix for X1; they are not registered in
`dc-tests.c`.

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
the final build, a manual UI check by clicking, a clean sbuild (with the build directory apart from the source directory for the mkenums rules) without the
generated files in the source package.

## Verifier

2026-12-12, round 1 (22754c6, card 2ebdeae): **INCOMPLETE**, REVIEWED. Library files, carried deltas, tarball, build
and the PulseAudio records checked out. Open points: no record of an out-of-tree build (the card had claimed one); the
UI checks' journal filter could not match GLib's messages; the changelog called 0a4eda0 the revision GNOME in 26.04
uses; smaller wording points (file count, session lines in the UI records, an unprivileged `apt-get check` line in the
install record, unlabelled cleanup values, no hash tying the harness tree to the tarball). Addressed: changelog
`b0c2fea`, rebuilt; out-of-tree check added; all target runs repeated on the b0c2fea build with the corrected scripts.

Round 2 (b0c2fea, card ae3d570): **PASS**, REVIEWED. All round-1 points resolved; two wording points (which records
carry the session line, the wording of DC condition 3 above) corrected afterwards.

## Gate (`gate/`)

- aptly db backup: `/home/claude/backups/UNITY-20261212-013-20261212T203841Z`, list sha256
  `76504ef5067db540f2191a6f9f6803237916c75216f540256503895f72fb1bac`.
- Added to `unity-resolute`: the `.dsc` with its tarball, five `.deb` and two `.ddeb`; every pool file equals the
  manifest's sha256.
- Snapshot `unity-resolute-20261212-013`; diff against the live `unity-resolute-20261212-003`: only the seven records of
  this build added (`snapshot-diff.txt`).
- Version safety: SAFE (`version-safety.json`).
- Peer notice: B's ACK (`peer-ack.txt`).

## Published

unity-control-center +unity5 published 2026-12-12 21:03:17Z (snapshot `unity-resolute-20261212-013`; signer proposal
`34ff020ea02a0a63` approved by May after the daily limit of automatic approvals). Served debs equal the build; upgrade
from the live repository on target and the UNITY-20261212-014 reproduction sequence: no crash
(`gate/target-verification.txt`). A first `publish_aptly.py` run stopped before any change because the signer did not
answer in time (the builder was under heavy disk load); the approval was not consumed.
