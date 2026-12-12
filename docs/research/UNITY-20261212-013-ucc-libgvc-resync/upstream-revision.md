# UNITY-20261212-013: upstream revision and forks (2026-12-12)

## Revision

- resolute gnome-shell 50.1-0ubuntu1.5: subprojects/gvc.wrap revision d2442f455844e5292cb4a74ffc66ecc8d7595a9f, no Ubuntu
  patch on gvc (the LP #2137545 patch from 49.2-1ubuntu2 was dropped at 50.beta, which carries the changes).
- resolute gnome-control-center 1:50.3-0ubuntu0.3: submodule subprojects/gvc at d2442f4; its two Ubuntu sound patches touch
  only panels/sound/cc-sound-panel.{c,blp}.
- Both orig tarballs' subprojects/gvc byte-identical to d2442f4.
- Upstream master 0a4eda0cdc2deb352bebc70ec697c42af46094e4 = d2442f4 + "mixer-control: Populate source state field"
  (gvc-mixer-control.c +18/-2). gnome-shell 50.2-50.7 pin 0a4eda0 (gnome-shell 55f53aa8); Cinnamon caught up to it (793d432).
- Recommendation: 0a4eda0 (alternative d2442f4 = exactly resolute's GNOME).

## Build

- meson subproject only (assert meson.is_subproject()); options package_name, package_version, pkglibdir, pkgdatadir,
  alsa (default true), static, introspection.
- deps: gio-2.0, gobject-2.0, libpulse >= 12.99.3 (Xwayland deadlock note, e2be83e), libpulse-mainloop-glib; alsa optional
  (HAVE_ALSA: headset-port chooser only). G_DEFINE_TYPE_WITH_PRIVATE, g_autoptr -> glib >= 2.44.
- glib-mkenums: gvc-enum-types from the ten public headers (gvc-mixer-stream.c includes gvc-enum-types.h).
- For our autotools panels/sound/Makefile.am: mkenums rule (configure.ac has GLIB_MKENUMS; template in
  panels/appearance/Makefile.am); HAVE_ALSA undefined or an alsa check; config.h GETTEXT_PACKAGE, PACKAGE_VERSION;
  -DG_LOG_DOMAIN="Gvc"; optionally raise PA_REQUIRED_VERSION from 2.0; gvc-channel-bar.c (UI) sits in
  libgnomevolumecontrol.la, move it to libsound_la_SOURCES.

## Forks

- Cinnamon cinnamon-desktop libcvc: 2d4f3560ae (2026-02-05, MR !31): 9 files +672/-946, removed their additions;
  249f587db0 (2026-02-08): 7 files +306/-5, re-added stream monitor and channel-map balance/fade/lfe, NULL-profile guards,
  icon names, symbols. Caller diff 0 (cinnamon JS/Python callers not checked). Follow-ups 0e1ee84, 9450ca9 (profile/port
  crash fixes), c0ed451, 793d432 (d2442f4, 0a4eda0).
- Budgie: budgie-control-center dcc5212405 (2026-03-07) submodule 8e7a5a4 -> d2442f4 (47 commits, 9 files +668/-635; header
  change only private gvc_mixer_card_{add,remove}_port); budgie-desktop 32c4149000 (2026-01-31) 5f9768a -> 47c47a4. Caller
  diff 0.

## Our delta 2012 copy -> 0a4eda0 (first look)

- No public API removed. Additions: GvcMixerStreamState + get/set_state + "state"; form-factor; port GType; headset port
  choice + set_headset_port; signals stream-changed, audio-device-selection-needed; ui-device icon-name/gicon; card port
  icon_name.
- Semantic: GVC_MIXER_UI_DEVICE_INVALID -1 -> 0; ui-device "stream-id" and get_stream_id int -> uint; card index gint ->
  guint. gvc-mixer-dialog.c compares with INVALID (~1689-1723) and reads stream-id into gint in four places.
- Our 624fa5d/06687df (and +unity4 dialog fix) to re-check against upstream.
