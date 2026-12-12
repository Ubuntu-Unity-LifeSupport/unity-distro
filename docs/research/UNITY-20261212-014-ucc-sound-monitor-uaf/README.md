# UNITY-20261212-014: Sound panel crash after card profile switches (level-meter stream)

unity-control-center 15.04.0+23.04.20230220-0ubuntu13+unity4, on our published +unity3 (UNITY-20261212-009).
Found during UNITY-20261212-009; present on +unity2 and +unity3 alike.

## Problem

With the Sound panel open, switching the sound card between profiles that remove and restore the input crashes the
panel (SIGSEGV). It happens under PulseAudio, our default; PipeWire is not tested here.

Stack (symbols from the +unity3 dbgsym, UNITY-20261212-009 card `pulseaudio/segv-stacks.txt`):
`g_object_set_data()` <- `stop_monitor_stream_for_source()` (`panels/sound/gvc-mixer-dialog.c:415`) <-
`active_input_update()` (`:802`) <- `_set_default_source()` <- `update_default_source_from_name()` <- `update_server()`.

Cause: `create_monitor_stream_for_source()` keeps the input `GvcMixerStream` of the level meter on the level bar with
`g_object_set_data()` and no reference (`:371`). When a profile without that input removes the source, the bundled
libgvc frees the stream (`remove_source()` / `remove_stream()` drop the last references); nothing clears the level
bar's pointer. The next `active_input_update()` calls `stop_monitor_stream_for_source()`, which writes `has-monitor` to
the freed object (`:415`). Whether this faults depends on what the freed memory holds at that moment.

## Reproduction (target-desktop, PulseAudio 17.0, analog card of the VM)

[`repro.sh`](repro.sh): opens `unity-control-center sound` in the running session, sets the card to
`output:analog-stereo+input:analog-stereo` (duplex), then switches profiles with `pactl`, as the panel's Hardware tab
would; after each step it records the panel state, whether a crash file appeared, the active profile, the sources,
the default source and the panel's level-meter record streams. Earlier versions of the script produced the
`repro-unity2*.txt`, `v2-unity2-default.txt` and `full-sequence-unity2.txt` records (without the per-step state).

- +unity2 (live then): input-only -> output-only -> duplex -> surround-2.1 -> duplex: SIGSEGV, 3 of 3
  (`repro-unity2-b*.txt`; `repro-unity2-b-stack.txt` is the unsymbolized stack of one of them, with the same frame
  shape: `g_object_set_data` <- libsound <- signal emission <- libsound <- libpulse). The full -009 sequence crashes too
  (`full-sequence-unity2.txt`).
- Without the input-only step (duplex <-> output-only, surround-2.1) no crash, also with `MALLOC_PERTURB_=165`
  (`repro-unity2.txt`, `repro-unity2-perturb.txt`), although the freed stream is written there as well: the fault
  depends on memory reuse.
- +unity3 (live now) with the current script: crash file at the return to duplex (`runs/unity3-default.txt`).

## Existing fix

None to take.
- GNOME's old `gvc-mixer-dialog.c` kept the bare pointer until the panel was rewritten in 3.31.90 (gnome-control-center
  652dd8bfc, 0799c864e; the new `cc-level-bar.c` keeps no `GvcMixerStream`).
- The upstream unity-control-center `ubuntu/devel` branch (a92a472) and Ubuntu's 0ubuntu16 carry the same file
  unchanged.
- mate-media (libmatemixer) and budgie-control-center (the rewritten GNOME panel) do not have this code.
- No bug report of this crash was found (Launchpad, GNOME GitLab, GitHub).

## Change

`bb0c1a3` on package branch `a/UNITY-20261212-014` (on +unity3 `3d86c16`), one line in
`create_monitor_stream_for_source()`: the level bar keeps the stream with `g_object_set_data_full (..., g_object_ref
(stream), g_object_unref)`. The reference is dropped when `stop_monitor_stream_for_source()` clears `"stream"` (after
its `has-monitor` write) or when the level bar is destroyed. `ce0be5d`: changelog 0ubuntu13+unity4.

Design Challenger (2026-12-12): APPROVE for this one line.
- It covers every path that frees the stream: profile switches, unloading the source, and a PulseAudio restart.
- A stream kept alive after removal is safe to finalize later; its finalize touches neither the context nor the
  control.
- The `pa_stream_disconnect failed, res = -15` warning for a removed source stays, as expected.
- A second dangling pointer of the same kind is not part of this change: the input volume bar's stream after a switch
  to a profile without input, reached by moving the input slider or mute. It is not reproduced, and is recorded as a
  known gap.

## Build

`sbuild` PASS in the 20261210T000000Z chroot with `--task-id UNITY-20261212-014` ([`build/`](build/)). Lintian as for
+unity3: `malformed-debian-changelog-version (for native)`, as on Ubuntu's own 0ubuntu13 source.

## Tests on target with the built debs (records in [`runs/`](runs/))

The built `unity-control-center`, `libunity-control-center1` and `unity-control-center-dbgsym` were installed over the
live +unity3 (`runs/install-unity4.txt`, sha256 there).

| Run | Result |
|---|---|
| default sequence, 3 runs (`unity4-default-*.txt`) | no crash; panel running 20 s after the last step |
| default sequence with `MALLOC_PERTURB_=165`, 3 runs (`unity4-perturb-*.txt`) | no crash |
| input-only / output-only / duplex / surround-2.1 three times, `MALLOC_PERTURB_=165` (`unity4-long.txt`) | no crash |
| duplex <-> output-only, surround-2.1 (`unity4-duplex-outonly.txt`) | no crash |
| the full UNITY-20261212-009 sequence (ports, volume, null and remap sinks, default sinks, source ports, all profiles including `off`, PulseAudio restart), without G_DEBUG and with `G_DEBUG=fatal-criticals` (`unity4-full-*.txt`) | panel running at the end, no crash file; no CRITICAL (on +unity3 the same two runs crashed at the switch to `output:analog-surround-21`, UNITY-20261212-009 `pulseaudio/pa-panel-unity3-nofatal.txt` and `-fatal.txt`) |
| valgrind memcheck, default sequence (`unity4-valgrind.txt`, `vg-u4-5058.log`) | `ERROR SUMMARY: 0 errors`; no invalid read or write. The other `vg-u4-*.log` files are forks of the panel that exec other programs and hold only valgrind's header |

The level meter follows the input: after each return to duplex the panel has one record stream on the new source
(`level-meter streams` lines), none left on removed sources. The runs made with the current `repro.sh` set
`G_SLICE=always-malloc` for the panel; the two full-sequence runs used the -009 script, which does not. The session
was unlocked at the start of every run record. Afterwards valgrind and the test debs were removed, the live +unity3 reinstalled and
the idle lock set back to 300 s (`runs/target-after-cleanup.txt`). PipeWire: not tested (no PipeWire target).

## Known gaps

- The input volume bar keeps the same kind of pointer (`gvc-mixer-dialog-stream`, `:1014-1015`); after a switch to a
  profile without input, moving the input slider or mute could touch a freed stream. Not reproduced. Also
  `add_stream()` reads an old stream pointer (`:1076`). With the libgvc and panel re-sync, UNITY-20261212-013.
- The level meter's `pa_stream` is not disconnected when the dialog is destroyed (not verified).

## Verifier

2026-12-12: round 1 **FAIL** on the card (a sentence said every run used `G_SLICE=always-malloc`; the two full-sequence
runs did not); diff, changelog, build and the red/green records checked out. Card corrected and the target state after
cleanup recorded; round 2 FAIL on one remaining wording (stack offsets),
corrected; round 3 **PASS**, REVIEWED.

## Gate (`gate/`)

- aptly db backup: `/home/claude/backups/UNITY-20261212-014-20261212T120141Z`, list sha256
  `ab50710ac4f6c9e8ec32bdd46629e4e6da17406cb579ee6404e7f9e0c155313b`.
- Added to `unity-resolute`: the `.dsc` with its tarball, five `.deb` and two `.ddeb`; every pool file equals the
  manifest's sha256.
- Snapshot `unity-resolute-20261212-014`; diff against the live `unity-resolute-20261212-009`: only the seven records of
  this build added (`snapshot-diff.txt`).
- Version safety: SAFE (`version-safety.json`).
- Peer notice: B's ACK (`peer-ack.txt`).

## Published

unity-control-center +unity4 published 2026-12-12 12:12:27Z (snapshot `unity-resolute-20261212-014`). Served debs equal
the build; upgrade from the live repository on target and the reproduction sequence: no crash
(`gate/target-verification.txt`).
