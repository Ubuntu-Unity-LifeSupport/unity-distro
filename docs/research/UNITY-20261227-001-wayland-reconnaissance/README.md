# UNITY-20261227-001: Unity on Wayland, one day of reconnaissance

DRAFT, paper half (2026-12-27). The machine half (questions 1, 2 and 5) follows; what is only read is marked (read).
Nothing here is a plan or a product. Date of all versions: 2026-12-27.

## Answer in short

To be written after the machine half.

## 1. Does it run?

**In Ubuntu 26.04's archive** (all universe but mir): Wayfire 0.10.0, wf-shell 0.10.0, wlroots 0.19.2, gtk4-layer-shell 1.3.0, gtk-layer-shell
0.10.0, labwc 0.9.3, Mir 2.25.2 (main), xdg-desktop-portal-wlr 0.8.1, swaylock, gtklock, swayidle, kanshi, wlr-randr, grim, slurp.
Upstream is at Wayfire 0.11.0 (July 2026), which needs wlroots 0.20; its build file can bring wlroots along.

**Packaging of Wayfire.** Orphaned in Debian, somebody has announced to adopt it, not in Debian testing
([tracker](https://tracker.debian.org/pkg/wayfire)); not in Ubuntu 26.10 (checked in the archive index). We would have to carry it ourselves.

(To follow: a session on the test machine, Xwayland, graphics.)

## 2. Effects and window functions

(To follow, by use.)

## 3. Part by part

Kept = as it is; adapted = the same code with changes; new = written anew; elsewhere = somebody else has it. Sizes are lines of code in our trees.
(*) = lead from a separate paper review made for May on 2026-12-27 (kept with the coordinator), compared with our sources.
"Our recent work" is what we repaired or wrote since September 2026 in that part; "-" = we did nothing there. An estimate, not a count of patches.

| Part | Today | On Wayland | Our recent work carries over | Why (read unless said) |
|---|---|---|---|---|
| Window manager, effects | compiz, unityshell plugin | elsewhere | no | the compositor is the window manager; compiz is X11 only |
| Launcher | Nux/OpenGL inside compiz, 26,000 | new | no | Nux draws inside compiz; look, rules and icons can be taken over, the drawing not |
| Panel | Nux bar + unity-panel-service (GTK3 menus), 6,000 + 5,000 | new bar; the service becomes the panel | in part | today the bar and the menus are two programs: the menu is opened at absolute screen coordinates and the service watches all input of the X display. A Wayland program can do neither, so the program that draws the bar must own the menus too. The indicator libraries know GTK3 only: the panel is GTK3 with gtk-layer-shell (*) |
| Dash, lenses | Nux, 23,000; scopes over D-Bus | new drawing; scopes kept | in part | UnityCore (15,000) has neither Nux nor X11: it talks to the scopes |
| HUD | Nux view 2,700, hud service | new view; service adapted | in part | the search stays; its view of the windows (BAMF, X11 properties, X11 window numbers) is written anew (*) |
| Indicators | separate services, menus over D-Bus | kept | yes | indicator-session has no X11 code; indicator-keyboard takes layout names from libxklavier and GDK (X11): that part has to change, and the switch itself is new |
| Global menu, GTK3 | appmenu-gtk-module | kept | yes | the module has a Wayland path and hands the menu's address to the compositor (`gtk_surface1.set_dbus_properties`), on by default |
| Global menu, GTK4 | our unity-gtk4-menu | probably kept | yes, if it holds | it sets the application's menu bar; GTK 4.22 hands that address over in the same way. Header-bar menus: to be tried |
| Global menu, Qt | KDE appmenu protocol | elsewhere | - | Qt programs need a platform theme that speaks it (plasma-integration); which one without KDE: open |
| Global menu, panel side | indicator-appmenu + BAMF | adapted | in part | "which window is active, where is its menu" comes from the compositor; every interface of ours that names a window by its X11 number needs a new kind of number (*) |
| Notifications | notify-osd (X11 window) | adapted or elsewhere | in part | a window on layer-shell; others exist |
| Lock screen | Unity's own, light-locker + LightDM | elsewhere or new | no | ext-session-lock: the compositor keeps the screen locked even if the locker ends. swaylock and gtklock are in the archive, wf-shell 0.11 has one. The whole class of faults we repaired this month (VT switches, grabs) does not arise |
| Login screen | LightDM, unity-greeter | kept | yes | LightDM can start a Wayland session; the login screen may stay on X11 |
| Settings daemon | unity-settings-daemon, 39 of 143 files with X11 | adapted, some parts new | in part | power, sound, colour, sharing carry over; keyboard, mouse, xrandr, clipboard, media keys belong to the compositor |
| Control center | unity-control-center | adapted | in part | display, keyboard, mouse, tablet panels need a new back end (wlr-output-management and the compositor's settings); the rest is GTK3 |
| Session start | cinnamon-session, systemd units | adapted | in part | the compositor replaces unity7.service; restart rules change: if the compositor ends, the programs end |
| Screenshots | gnome-screenshot | elsewhere | - | grim and slurp; or the portal |
| Screen sharing | X11: every program sees all | elsewhere | - | xdg-desktop-portal-wlr and PipeWire |
| Input methods | ibus over X11 and GTK modules | open | - | Wayfire has input-method v1; v2 is an option, off (helper's reading) |
| Keyboard layouts | X11 groups, indicator-keyboard | new switch | in part | the compositor owns the layout; the indicator asks it |
| Accessibility | at-spi, Orca, on-screen keyboard | open | - | at-spi stays; global keys, magnifier and synthetic input depend on the compositor |
| HiDPI, several monitors | X11: one scale | better | no | a scale for each monitor is the compositor's work |

## 4. Who else, and which base

Read by a helper and checked in part; the table: [others.md](others.md).

**Checked by reading the source:** Wayfire 0.11 stores a window's menu address from the KDE protocol and from GTK's, and hands it out over its IPC
(`plugins/protocols/kde-appmenu.cpp`, 114 lines; `gtk-shell.cpp`, 413 lines; `window-rules/get-view-property`). GTK's half is switched off by default
(`gtk-shell/global_menu_bar`). Wayfire 0.10.0 has neither. The two files are plugins of their own, so they might be built for 0.10.0: to be tried.

| Base | One reason for | One reason against |
|---|---|---|
| Wayfire | plugins in C++ in the manner of compiz, many of its effects, and the only one with the way for the global menu | nobody packages it; on 26.04 we would carry it, and wlroots 0.20 for the newest |
| Mir (MirAL) | maintained by Canonical, in main | a library: every effect and the global menu to be written |
| labwc | in daily use as Ubuntu Budgie 26.04's compositor | no animations and no IPC of its own, by its own README |

**To watch: Polo**, MATE's compositor on libweston ([changelog](https://github.com/KeremSoke/polo/blob/main/CHANGELOG.md)): first release in November 2026,
global menus since 1.2.0 through a protocol of its own (`mate_appmenu_manager_v1`, in mate-desktop 1.29.4), scale, expo, cube. MATE intends it to
replace its Wayfire session. Six weeks old; one author by what the helper saw. It brings libweston 16 along and its README has build steps for Ubuntu 26.04 (to be tried).

**A Unity shell on Wayland:** one demonstration, by Muqtxdir, May 2026, Wayfire with gtk4-layer-shell and libadwaita; no repository
([OMG! Ubuntu](https://www.omgubuntu.co.uk/2026/05/ubuntu-unity-desktop-wayfire-recreation)).

## 5. The first visible piece

Guess to be tested: a panel with our global menu and the indicators. What speaks for it by reading: the indicators are services already, GTK3 and GTK4
programs can hand over their menus without a change, and the panel is small beside launcher and Dash.

## 6. Time

No figure yet.
