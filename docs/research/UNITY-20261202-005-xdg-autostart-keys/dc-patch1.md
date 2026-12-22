# Design Challenger, patch review round 1 (2026-12-20): REVISE

Implementation faithful to design revision 3: old rule unchanged without the new key; rule matches cinnamon-session
(phase list, strtol, enabled reading, every condition form); winning-file logic matches append_app /
add_autostart_app_internal; directories on target match cinnamon-session's environment; the moved session lookup is
identical (and no longer leaks paths); unit names match systemd 259's generator on a fixture (incl. non-ASCII); drop-in
content matches systemd's own line; ASan/UBSan clean; packaging and changelog fine.

Required, and done:
1. `Hidden=yes/on/t` (systemd: hidden, GLib: not) would now be started by cinnamon-session when it has a qualifying
   key: the rule leaves such entries to systemd (no unit, not started). `X-systemd-skip=yes` with a key is started once
   by cinnamon-session (noted in the card).
2. Unit tests added: Hidden and X-systemd-skip as `yes`; a user `unity.session` without the new key (no drop-ins); only
   the first DesktopName in the condition, nothing from a session with the first key only.
3. Full package build with the meson test, and the generator in the deb: the sbuild.
4. On target: the installed generator under `strace -f -e connect` with the manager's environment; the generator now
   sets `GIO_USE_VFS=local` and `GSETTINGS_BACKEND=memory` before any GIO call.

Optional, done: DesktopName checked before it goes into ExecCondition; the unit test is hermetic (roots of the
per-session directories overridable, the temporary directory removed), with an `xdg-unity` per-session fixture; the
TryExec/PATH difference noted in the card; unity-session changelog wording.
