# libgvc inventory: unity-control-center panels/sound vs libgnome-volume-control 0a4eda0

Our tree: unity-control-center ce0be5d (0ubuntu13+unity4), panels/sound.
Upstream: libgnome-volume-control 0a4eda0 ("mixer-control: Populate source state field", 2026-05-14), 121 commits.

This inventory was made before the design review; where it says "optional", "probably" or "consider", the decision
and the carried delta are in [README.md](README.md).

There are no debian/patches; panels/sound in git is what gets built.

## 1. Public API: ours -> upstream

### Functions
Removed: **none** (every function declared in our 13 library headers still exists upstream).
Renamed: **none**.

Signature/return type changed (ABI-relevant):
| header | symbol | ours | upstream |
|---|---|---|---|
| gvc-mixer-stream.h | gvc_mixer_stream_get_card_index | `gint` | `guint` |
| gvc-mixer-stream.h | gvc_mixer_stream_set_card_index | `(…, gint card_index)` | `(…, guint card_index)` |
| gvc-mixer-stream.h | gvc_mixer_stream_get_type | `(void)` | `(void) G_GNUC_CONST` |
| gvc-mixer-ui-device.h | gvc_mixer_ui_device_get_stream_id | `gint` | `guint` |

Parameter-name-only changes (no effect): gvc_mixer_{sink,source,sink_input,source_output}_new `map`->`channel_map`; gvc_mixer_control_get_stream_from_device `dev`->`device`; all gvc_mixer_ui_device_* `dev`->`device`; gvc_mixer_ui_device_set_profiles `profiles`->`in_profiles`.

Added:
- gvc-mixer-control.h: `gvc_mixer_control_set_headset_port (GvcMixerControl*, guint id, GvcHeadsetPortChoice choices)`
- gvc-mixer-stream.h: `gvc_mixer_stream_port_get_type` (GvcMixerStreamPort is now a boxed type, G_DEFINE_BOXED_TYPE), `gvc_mixer_stream_get_form_factor`, `gvc_mixer_stream_set_form_factor`, `gvc_mixer_stream_get_state`, `gvc_mixer_stream_set_state`
- gvc-mixer-ui-device.h: `gvc_mixer_ui_device_get_icon_name`, `gvc_mixer_ui_device_get_gicon` (header now includes <gio/gio.h>)
- gvc-mixer-card-private.h: `gvc_mixer_card_add_port`, `gvc_mixer_card_remove_port`

Unchanged headers: gvc-channel-map.h, gvc-channel-map-private.h, gvc-mixer-control-private.h, gvc-mixer-event-role.h, gvc-mixer-stream-private.h.

### Types / enums / macros
- New enum `GvcHeadsetPortChoice` (gvc-mixer-control.h): NONE=0, HEADPHONES=1<<0, HEADSET=1<<1, MIC=1<<2.
- New enum `GvcMixerStreamState` (gvc-mixer-stream.h): GVC_STREAM_STATE_INVALID, _RUNNING, _IDLE, _SUSPENDED; GType `GVC_TYPE_MIXER_STREAM_STATE` from generated gvc-enum-types.h.
- `GVC_MIXER_UI_DEVICE_INVALID`: **-1 -> 0**.
- `GvcMixerCardPort` struct: new field `char *icon_name` inserted after `human_port` (layout change; only the library allocates these).
- `GvcMixerControlClass`: new vfunc slots `stream_changed` (after stream_added) and `audio_device_selection_needed` (at end) — layout change, matters only for subclasses (none in tree).
- gvc-pulseaudio-fake.h (included by gvc-channel-map.h, gvc-mixer-stream.h): the `#define pa_context gpointer` etc. fakes are no longer limited to `#ifdef WITH_INTROSPECTION`; they now apply whenever PA_API_VERSION is undefined, i.e. when a gvc header is included before <pulse/pulseaudio.h>. Checked: every UI .c that includes gvc library headers (cc-sound-panel.c:32, gvc-balance-bar.c:31, gvc-channel-bar.c:27, gvc-combo-box.c:31, gvc-mixer-dialog.c:33, gvc-speaker-test.c:32) includes <pulse/pulseaudio.h> first -> no effect.

### Signals
GvcMixerControl:
- Added `stream-changed` (guint id), class slot stream_changed.
- Added `audio-device-selection-needed` (guint id, gboolean show_dialog, guint choices[GvcHeadsetPortChoice]); class offset 0; emitted only inside `#ifdef HAVE_ALSA` code.
- All 13 existing signals unchanged in name and parameters (state-changed, stream-added, stream-removed, card-added, card-removed, default-sink-changed, default-source-changed, active-output-update, active-input-update, output-added, input-added, output-removed, input-removed — all `(guint)`). Only marshaller changed to NULL (generic) — no effect.
GvcChannelMap `volume-changed (gboolean)`: unchanged.

Behaviour of existing signals (upstream 52d0c7a, cd6c3c8, 05c9f28 — 2026-01): `active-output-update`/`active-input-update` are **no longer emitted from gvc_mixer_control_change_output()/set_default_sink()/set_default_source()**; they come only from _set_default_sink/_set_default_source (server reports new default) and the port-notify handlers.

### Properties
| class | property | change |
|---|---|---|
| GvcMixerUIDevice | `stream-id` | `g_param_spec_int (-1..G_MAXINT, default -1)` -> `g_param_spec_uint (0..G_MAXUINT, default 0)` |
| GvcMixerUIDevice | `icon-name` | added (string, READWRITE|CONSTRUCT) |
| GvcMixerStream | `form-factor` | added (string) |
| GvcMixerStream | `state` | added (enum GVC_TYPE_MIXER_STREAM_STATE, default INVALID) |
All other properties (card: index,id,pa-context,name,icon-name,profile; control: name; event-role: device; stream: index,id,channel-map,pa-context,volume,decibel,name,description,application-id,icon-name,sysfs-path,is-muted,can-decibel,is-event-stream,is-virtual,port,card-index(long); ui-device: description,origin,card,port-name,type,port-available) unchanged except added G_PARAM_STATIC_STRINGS.

## 2. Callers outside the library

Includers of gvc headers (grep 'gvc-mixer|GvcMixer|gvc_mixer|gvc-channel-map|GvcChannelMap' over *.c/*.h/*.am/*.in):
only panels/sound — 8 .c (cc-sound-panel, gvc-balance-bar, gvc-channel-bar, gvc-combo-box, gvc-level-bar, gvc-mixer-dialog, gvc-sound-theme-chooser, gvc-speaker-test) + their 8 .h; plus panels/sound/Makefile.am and po/POTFILES.in. **Nothing in shell/ or any other panel.**
Note: gvc-channel-bar.{c,h} are UI but built into libgnomevolumecontrol.la (Makefile.am); upstream has no channel-bar (it was in 9b6e671, later dropped) — it stays ours.

63 distinct library functions are called by these files; **all 63 exist upstream**. All 7 control signals the dialog connects to (stream-added/removed, output-added/removed, input-added/removed, active-output-update, active-input-update) exist with the same signature. Private headers used by callers: gvc-mixer-dialog.c:49 gvc-mixer-control-private.h (gvc_mixer_control_get_pa_context, :330, :410) and gvc-balance-bar.c:34 gvc-channel-map-private.h (gvc_channel_map_get_cvolume, :512) — both unchanged upstream. Structs read by callers (GvcMixerCardProfile in gvc-combo-box.c:213, gvc-mixer-dialog.c:1729; GvcMixerStreamPort in gvc-combo-box.c:235) are unchanged. No caller uses card_index, form-factor, state, GvcMixerCardPort.

**Nothing fails to compile.** Uses of changed API (all in gvc-mixer-dialog.c):
| line | code | issue | change |
|---|---|---|---|
| 1192, 1196 | `gint stream_id; g_object_get(input,"stream-id",&stream_id,…)` | prop is uint now (same size, works) | `guint` |
| 1263, 1267 | `gint sink_stream_id; … "stream-id", &sink_stream_id` | same | `guint` |
| 1420, 1423, 1428 | `gint sink_stream_id` + `%i` in g_debug | same | `guint`, `%u` |
| 1459, 1462, 1467 | `gint stream_id` + `%i` | same | `guint`, `%u` |
| 1689, 1714 | `gint active_output = GVC_MIXER_UI_DEVICE_INVALID` used as "no UI device id" sentinel | INVALID is 0 now; UI-device ids start at 1 in both copies, so still correct | none needed (optionally guint) |
| 1721, 1723 | `gint stream_id = gvc_mixer_ui_device_get_stream_id(output); if (stream_id == GVC_MIXER_UI_DEVICE_INVALID)` | returns guint, INVALID 0; stream ids start at 1 -> still correct | `guint` |
| 431-447, 1352-1380 | handlers for active-output/input-update | upstream now emits these only when the server reports the new default (not synchronously from change_output); handler already tolerates an unknown id (g_warning, return) | none; behaviour to retest |

Count: 1 file (gvc-mixer-dialog.c), ~10 lines, all optional type hygiene. 0 lines required for compilation.

## 3. Unity/Ubuntu deltas inside our library copy vs 9b6e671

(as of 0ubuntu11 = 36d2b38, before our -009 work; 5 hunks in gvc-mixer-control.c + 1 in gvc-mixer-ui-device.c)
| delta | file | status upstream |
|---|---|---|
| profile_swapping_device_id reset moved inside the stream-match `if` (sink and source), debug "…default source" | gvc-mixer-control.c update_sink/update_source | **already upstream**: ce8e488 (2014-09-19, "Fix selecting Bluetooth input when on A2DP profile"), identical; HEAD :1626, :1753. Obsolete as a carried change. |
| port availability compared as `(a == PA_PORT_AVAILABLE_NO) != (b == PA_PORT_AVAILABLE_NO)` | gvc-mixer-control.c update_card | **already upstream**: fac3a90 (2014-09-18, bgo#697545) identical; since 10a3c0a/82fed08 rewritten as was_available/is_available (HEAD :2073-2088). Obsolete. |
| icon `"unity-sound-panel"` for System Sounds stream (was multimedia-volume-control) | gvc-mixer-control.c update_event_role_stream | **Unity-only.** Upstream now `"audio-x-generic"` (a1ae68f). Keep only if we want Unity branding on the "System Sounds" row; 1 line. |
| icon `"unity-sound-panel"` for PA_PROP_APPLICATION_ICON_NAME of our PA client | gvc-mixer-control.c gvc_mixer_new_pa_context | **Unity-only.** Upstream still `"multimedia-volume-control"` (HEAD :3487). Cosmetic (icon other mixers show for the panel's client); 1 line. cc-sound-panel.c:108 uses the same icon for the window. |
| skip profiles with n_sinks == 0 && n_sources == 0 | gvc-mixer-ui-device.c set_profiles | **already upstream**: ed0ec42 (2013-02-14, bgo#693654), HEAD :396-399. Obsolete. |

Our own -009 / follow-up changes (not in 9b6e671):
- gvc-mixer-stream.c (free_port, set_ports replaces list, no g_assert_not_reached in get_port): backports of 806b8e2/3b78fc4/02419f8 — upstream has them. Obsolete.
- gvc-mixer-control.c backports (806b8e2, 3b78fc4, 02419f8, b9d0b12, 3e68238, 8bf60ee, d2442f4, 3984af0) — upstream. Obsolete.
- 624fa5d "skip UI devices without a card when ports are matched": upstream match_stream_with_devices handles card==NULL (c5ab603, HEAD :1252-1257). Obsolete.
- 06687df sync_devices: portless BT stream on a portless card stays bound to the card device (only because we lack 10a3c0a). Upstream has 10a3c0a (card ports added later) and clears unconditionally (HEAD :1356-1359). Probably obsolete; must be re-verified on target with PipeWire 1.6 BT profile switch.
- 06687df NULL-device guards before emitting active-*-update:
  - gvc_mixer_control_set_default_source(), gvc_mixer_control_change_output(): upstream no longer emits there (52d0c7a/cd6c3c8/05c9f28). Obsolete.
  - on_default_source_port_notify(): upstream still unguarded (g_debug with get_description(NULL) + emit get_id(NULL)) HEAD :910-931. **Still needed** (carry ~6 lines).
  - _set_default_sink(): upstream emits with get_id(output) without NULL check (HEAD :1064-1072). **Still needed** (~3 lines). (_set_default_source upstream already guarded.)
- Possible upstream weak spot to watch: gvc_mixer_control_change_output() HEAD :617-620 dereferences `active_port->port` although gvc_mixer_stream_get_port() may now return NULL (portless/BT sink with ports on card). Not in our copy's form either; consider guarding when carrying.
- bb0c1a3 (+unity4, monitored input stream ref) is in gvc-mixer-dialog.c (UI) — unaffected by a library swap.

## 4. Upstream files we lack; build implications

Upstream tree: 10 .c + 13 .h library files (same set as ours, incl. gvc-mixer-control-private.h which we already have), plus test-audio-device-selection.c (ALSA-only test exe), meson.build, meson_options.txt, README.md, libgnome-volume-control.doap. Generated: gvc-enum-types.{c,h}, config.h.
Per-file diff size ours vs upstream (changed lines): channel-map 14, card 174, control 1400, event-role 32, sink 11, sink-input 11, source 11, source-output 63, stream 373, ui-device 208.
gvc-mixer-source-output.c: upstream implements push_volume (pa_context_set_source_output_volume) and change_is_muted (pa_context_set_source_output_mute); ours are FIXME stubs. Also G_DEFINE_TYPE_WITH_PRIVATE everywhere instead of g_type_class_add_private (removes GLib deprecation warnings).

Build needs for panels/sound/Makefile.am:
- **glib-mkenums: yes.** Only gvc-mixer-stream.c includes "gvc-enum-types.h" and uses GVC_TYPE_MIXER_STREAM_STATE (for the `state` property). Meson uses gnome.mkenums_simple over the 10 public headers (enums: GvcMixerControlState, GvcHeadsetPortChoice, GvcMixerStreamState, GvcMixerUIDeviceDirection). configure.ac:43 already has AC_PATH_PROG([GLIB_MKENUMS]); precedent rules in panels/bluetooth/gnome-bluetooth/lib/Makefile.am:77-100 (inline --fhead/--vhead). Template must produce `gvc_mixer_stream_state_get_type` and `#define GVC_TYPE_MIXER_STREAM_STATE`. Add to BUILT_SOURCES/CLEANFILES and libgnomevolumecontrol_la_SOURCES. (~25 Makefile.am lines)
- **ALSA: optional.** `HAVE_ALSA` gates verify_alsa_card + the whole headset "what did you plug in" logic and the only emits of audio-device-selection-needed. Our config.h does not define HAVE_ALSA -> code compiled out, no libasound2-dev needed. Enabling it without a handler for audio-device-selection-needed gives no benefit (nobody in the panel calls gvc_mixer_control_set_headset_port).
- config.h symbols used: GETTEXT_PACKAGE (configure.ac:35 already), PACKAGE_VERSION (autoconf default, already used by our copy), HAVE_ALSA (absent = off). WITH_INTROSPECTION not needed. Meson also sets -DG_LOG_DOMAIN="Gvc"; ours gets "sound-cc-panel" from PANEL_CFLAGS — fine.
- Dependencies: libpulse >= 12.99.3 (configure.ac:112 PA_REQUIRED_VERSION=2.0, debian/control libpulse-dev >= 1:2.0 — real build env is far newer; bumping the floor is optional). Code uses `#if PA_PROTOCOL_VERSION >= 34`. GLib: g_autoptr/g_autofree (2.44), G_DEFINE_TYPE_WITH_PRIVATE (2.38), G_DEFINE_BOXED_TYPE — configure.ac GLIB_REQUIRED_VERSION=2.31.2 is nominal only; gio-2.0 now needed by gvc-mixer-ui-device.h (already in COMMON_MODULES via the panel).
- Translations: library strings identical (`_("Disabled")`, `_("System Sounds")`); po/POTFILES.in needs no change.

## Swap cost summary
- Replace 23 library files (10 .c, 13 .h) with upstream 0a4eda0.
- Makefile.am: add gvc-enum-types generation (~25 lines).
- Re-carry on top: 2 icon lines (optional, Unity branding) + 2 NULL guards (~9 lines, needed). Drop 3 old Ubuntu deltas and all -009 backports (upstream). Re-verify the 06687df portless-BT case.
- Callers: 0 required edits; ~10 optional type lines in gvc-mixer-dialog.c.
