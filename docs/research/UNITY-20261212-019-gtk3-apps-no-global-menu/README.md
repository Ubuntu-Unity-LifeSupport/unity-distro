# dconf-editor, seahorse and gnome-taquin export no global menu (UNITY-20261212-019)

```yaml
task: UNITY-20261212-019
from: UNITY-20261017-007's survey (no "menubar filled" from unity-gtk4-menu 0.14 within 12 s)
status: not a unity-gtk4-menu gap: all three are GTK 3 applications
```

## Facts (target2, live archive, 2026-12-12; logs/)

- **All three are GTK 3** (logs/01, `ldd`):
  - dconf-editor 49.0-1: libgtk-3 and libhandy-1;
  - seahorse 47.0.1-3build1: libgtk-3 and libhandy-1;
  - gnome-taquin 3.38.1-4build1: libgtk-3.
- **unity-gtk4-menu does not apply.** It hooks GTK 4 only, so its log could not show a fill for them.
- **The Unity session's global menu for GTK 3** comes from appmenu-gtk3-module 25.04-1build1. The session sets
  `GTK_MODULES=appmenu-gtk-module:gail:atk-bridge` and `UBUNTU_MENUPROXY=1` (logs/02). That module exports a
  window's GtkMenuBar and the application menu. It does not export a menu kept in a header-bar menu button, which is
  where dconf-editor and seahorse keep theirs.
- **This is a known gap.** The 2026-09-26 DECISIONS record ("gtk-nocsd global menu gaps") lists GTK 3 as estimated,
  not built.

## Conclusion

Nothing for unity-gtk4-menu to do. A global menu for GTK 3 header-bar menus would be new work in the GTK 3 path
(appmenu-gtk3-module, or gtk-nocsd's GTK 3 side) and would need its own task and decision.
