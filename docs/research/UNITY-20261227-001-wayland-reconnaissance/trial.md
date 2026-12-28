# The trial on the machine: raw notes

On a throw-away state of a test machine, put back afterwards. Tables are cut to notes.

## Wayfire on the test machine (VirtualBox, vmwgfx), 2026-12-28 04:32-04:40Z. Wayfire 0.10.0-1 (archive) + our build of the two menu plugins of 0.11.0 + a 30-line IPC plugin; wf-shell 0.10.0
Start: as a session from LightDM (/usr/share/wayland-sessions/wayfire.desktop), yes. RAM 142 MB wayfire, 65 MB wf-panel, 78 MB Xwayland.
Needed on this virtual machine only: WLR_NO_HARDWARE_CURSORS=1 (without it every frame is refused: "Cursor dimensions exceed device max 0", black screen); XWAYLAND_NO_GLAMOR=1 and GSK_RENDERER=cairo for GTK4
("importing the supplied dmabufs failed": Xwayland and nautilus lose the connection).
Needed by any session: hand the environment to the user bus (dbus-update-activation-environment); without it GTK4 programs waited 25 s and more for the settings portal and showed no window.
Menu trial (address stored by the compositor, listing read over D-Bus by wfmenu.py):
| program | toolkit | address | menu read |
| Mousepad | GTK3, own menu bar | yes, gtk-shell | yes, all entries with their actions; hides its own bar when the shell says it shows menus. Our appmenu-gtk-module adds a second copy of the same menu to it |
| gtk4-print-editor | GTK4, own menu bar | yes, gtk-shell | yes |
| nautilus, gtk4-widget-factory | GTK4, menu in the header bar | only with our unity-gtk4-menu | yes; it works on Wayland without a change of code, but is switched on only when XDG_CURRENT_DESKTOP names Unity (forced for the trial) |
| FeatherPad | Qt 6.10 | yes, KDE protocol, spoken by Qt itself | yes; only when com.canonical.AppMenu.Registrar is on the bus (stand-in for the trial; in Unity the panel owns it); hides its own bar |
| xterm | Xwayland | none (no menu); X11 programs with menus not tried, the plugin does not read their properties |
Effects and window functions (by keys, IPC and pictures shots/): spread yes (scale, with titles); overview of workspaces 2x2 yes (expo; panel shown on each); switcher yes (coverflow look, no icons row); snap to half yes;
maximize yes; workspaces yes; send window to a workspace yes (IPC; the default key did nothing in the trial); minimize, always on top, sticky yes (IPC); keyboard layout read and set over IPC yes; second output yes (headless);
scale 1.5 for one output yes; lock with ext-session-lock yes; locker killed: stays locked, emergency picture, a new locker takes over, password opens; on the monitor pieces of window text shine through at the edges of
that picture (upstream issue 2961). Server-side frames: xterm yes; Mousepad with gtk-nocsd has none: open.
Compositor ended by signal: all programs end, LightDM shows the login screen.

## KWin 6.6.7-0ubuntu0.1 without Plasma, the same machine, 04:43-04:45Z (60 packages with --no-install-recommends, plasma-integration among them; memory 189 MB)
Start as a session from LightDM: yes (kwin_wayland --xwayland --exit-with-session). No setting needed for the cursor of the virtual graphics card; XWAYLAND_NO_GLAMOR and GSK_RENDERER=cairo were set as before, not tried without.
Menu address handed out by KWin (org_kde_plasma_window_management, read by kwmenus.c): FeatherPad (Qt) yes; Mousepad (GTK3), gtk4-print-editor and nautilus (GTK4, our unity-gtk4-menu forced) none: KWin offers no gtk_shell1.
Frames: every window has one, Mousepad with gtk-nocsd too. Snap to half: yes. Overview and spread: did nothing; the log says their QML modules are missing ("org.kde.plasma.extras" is not installed): they need parts of
Plasma, not installed for the trial. Protocol list: layer-shell yes; ext-session-lock, wlr-screencopy, wlr-output-management, wlr-foreign-toplevel: no; KDE's own ones instead.

## Polo 1.2.1, built from its source on 26.04 (its build file brings weston 16.0.2 with its patches; 727 steps, about 5 minutes on two cores, 21 MB installed), 04:44-04:47Z
Start as a session from LightDM: yes, without the cursor setting (libweston); 131 MB. Frames in MATE's manner on every window, Mousepad with gtk-nocsd too.
Menu address handed to a panel (mate_appmenu_manager_v1, read by polomenu.c): sends the active window with title and pid at every change; FeatherPad (Qt) with address; Mousepad (GTK3) and gtk4-print-editor (GTK4)
without: Polo offers gtk_shell1 and both programs sent their menu bar's path over it, but Polo uses it for the bell only (source: src/shell/bell.vala).
Privileged protocols only for programs it started as trusted or root-owned ones on a list: a program from ssh was refused. Wayfire's IPC socket has no such check (paper review).
Overview by Super+W: nothing happened in this bare trial (MATE's own settings schemas not installed): not judged. Alt+Tab changed the window.
