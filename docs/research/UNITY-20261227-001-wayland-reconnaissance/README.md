# UNITY-20261227-001: Unity on Wayland, one day of reconnaissance

27 and 28 December 2026: an evening of reading and half an hour of trials on a test machine (VirtualBox), after the packages were there. Nothing here is a plan or a product. "Seen" = done on the
machine; "read" = from source or pages. Versions are of 2026-12-28. Details of the trial: [trial.md](trial.md), its small programs: [trial-tools](trial-tools).

## Answer in short

- **The point the whole idea depends on, the global menu, works.** On Wayfire the menus of GTK3, GTK4 and Qt programs reached the compositor and could be
  read from outside, the way our panel would read them (seen). GTK4 programs with their menu in the header bar work through our own unity-gtk4-menu, unchanged.
- **Of the three compositors we tried only Wayfire takes the menus of all three toolkits.** KWin and Polo handed over Qt's menus and none from GTK (seen).
- **Its price is packaging.** Nobody maintains it in Debian and it is gone from Ubuntu 26.10. We would carry it.
- **The part that is ours stays the biggest work:** launcher, panel, Dash and HUD are drawn inside compiz and have to be drawn anew.
- **First visible piece: the panel with the global menu and the indicators**, as guessed. The trial supports it.

## 1. Does it run?

**In Ubuntu 26.04's archive** (all universe but mir): Wayfire 0.10.0, wf-shell 0.10.0, wlroots 0.19.2, gtk4-layer-shell 1.3.0, gtk-layer-shell
0.10.0, labwc 0.9.3, Mir 2.25.2 (main), xdg-desktop-portal-wlr 0.8.1, swaylock, gtklock, swayidle, kanshi, wlr-randr, grim, slurp.
Upstream is at Wayfire 0.11.0 (July 2026), which needs wlroots 0.20; its build file can bring wlroots along.

**Packaging of Wayfire.** Orphaned in Debian, somebody has announced to adopt it, not in Debian testing
([tracker](https://tracker.debian.org/pkg/wayfire)); not in Ubuntu 26.10 (checked in the archive index). We would have to carry it ourselves.

**On the machine (seen).** All three start as a session from LightDM.

| | Wayfire 0.10.0 | KWin 6.6.7, without Plasma | Polo 1.2.1, built by us |
|---|---|---|---|
| How it got there | archive, 34 packages with the test programs | archive, 60 packages more | its source, 5 minutes on two cores |
| Memory of the compositor | 142 MB | 189 MB | 131 MB |
| X11 programs (Xwayland) | yes | yes | yes |
| Window frames | X11 programs get one, Qt draws its own; a GTK3 program with our gtk-nocsd had none, why is open | every window | every window |
| If the compositor ends | all programs end, LightDM shows the login screen | not tried | not tried |

This virtual graphics card needs help that a real one should not: without "no hardware cursor" Wayfire stays black, and Xwayland and GTK4 have to draw in software.
Real hardware was not tested. Any session of ours must also tell the user's services that it is a Wayland one; without that GTK4 programs showed no window for half a minute and longer.

**The global menu (seen).**

| Program | Wayfire + two plugins | KWin | Polo |
|---|---|---|---|
| Mousepad (GTK3) | yes | no | no |
| Print Editor (GTK4, own menu bar) | yes | no | no |
| Files (GTK4, header-bar menu, with unity-gtk4-menu) | yes | no | not tried |
| FeatherPad (Qt 6) | yes | yes | yes |

- The two plugins are Wayfire 0.11's (114 and 413 lines). They build for the 0.10.0 of Ubuntu 26.04 with a few changed lines. Carrying them is far less than carrying 0.11, which
  also needs wlroots 0.20.
- Qt speaks KDE's menu protocol by itself. It hands its menu over only while somebody owns `com.canonical.AppMenu.Registrar`; in Unity our panel does.
- Mousepad and FeatherPad then hide their own menu bar, as in Unity today.
- Our appmenu-gtk-module added a second copy of the menu to Mousepad: to be looked at. X11 programs with menus were not tried.
- For KWin and Polo the gap is GTK only. vala-panel-appmenu is writing a GTK module that speaks KDE's protocol, this month (read, from the review named in section 3).

## 2. Effects and window functions

Wayfire 0.10.0, seen unless said:

| Unity today | Wayfire | |
|---|---|---|
| Spread (Super+W) | there | with titles |
| Overview of workspaces (Super+S) | there | the panel is drawn on every workspace |
| Alt+Tab | different | windows in a row in depth; no icon strip |
| Snap to a half, maximize | there | |
| Workspaces, move a window to another | there | |
| Minimize, always on top, on all workspaces | there | |
| Launcher's edge and Super held down | missing | tap of Super exists; a long press needs a plugin of ours (read) |
| Menu in the title bar | missing | the frame is drawn by the compositor and cannot open a GTK menu: unsolved (read) |
| Keyboard layout | different | read and set over the compositor's interface |
| Two monitors, scale 1.5 on one | there | second monitor simulated |
| Screen lock | better | the locker was killed: the screen stayed locked, a new locker took over, the password opened. Flaw: at the edges of the emergency picture pieces of window text shine through (known upstream, issue 2961) |

KWin: snapping works; overview and spread did nothing because they need parts of Plasma. It has no ext-session-lock. Polo: not judged beyond start, frames and Alt+Tab; it is the
strictest about which program may use the panel's protocols, where Wayfire asks nobody (read).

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
| Global menu, GTK3 | appmenu-gtk-module | kept | yes | seen: programs with a GTK menu model need no module at all; for the others the module has a Wayland path and hands the menu's address to the compositor (`gtk_surface1.set_dbus_properties`), on by default |
| Global menu, GTK4 | our unity-gtk4-menu | kept | yes | seen: header-bar menus arrive without a change of its code; it only has to be switched on for the new session's name |
| Global menu, Qt | KDE appmenu protocol | elsewhere | - | seen: Qt 6 does it by itself, without a KDE theme |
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

Table with the marks of what was checked: [others.md](others.md).

| Base | One reason for | One reason against |
|---|---|---|
| **Wayfire** | the global menu works with all three toolkits, and most of compiz' window functions are there | nobody packages it; on 26.10 it is gone |
| **KWin** | maintained and in every Ubuntu release, runs without Plasma | GTK menus do not arrive, no ext-session-lock, overview needs parts of Plasma |
| **Mir (MirAL)** | Canonical maintains it, in main | a library: every effect and the global menu to be written |

**Polo** ([changelog](https://github.com/KeremSoke/polo/blob/main/CHANGELOG.md)) is to be watched: MATE means to replace its Wayfire session by it, it already tells a panel the active
window and its menu, and it builds on 26.04. It is six weeks old, by one author as far as we saw, and takes no menus from GTK programs yet. If MATE leaves Wayfire, Wayfire has one user less.
labwc rules out animations and an interface of its own by its README.

**A Unity shell on Wayland:** one demonstration, by Muqtxdir, May 2026, Wayfire with gtk4-layer-shell and libadwaita; no repository
([OMG! Ubuntu](https://www.omgubuntu.co.uk/2026/05/ubuntu-unity-desktop-wayfire-recreation)).

## 5. The first visible piece

**The panel with the global menu and the indicators.** What the trial and the reading say for it:

- the menu's address arrives for all three toolkits, and the listing over D-Bus is a small program (70 lines in the trial);
- the indicators are services already and speak D-Bus; their menus can be drawn by GTK3 only, so the panel is GTK3 with gtk-layer-shell, which is in the archive;
- it is the smallest of our own parts and shows at once what is Unity.

What it does not answer: menus in the title bar, launcher and Dash. The panel would have to own the indicator menus itself (section 3), a real change of unity-panel-service.

## 6. Time

No figure. What we have seen: the two plugins were adapted and built within minutes, and the three compositors with their programs were tried within half an hour. That says something about the ground, and
nothing about launcher, Dash, settings and lock screen. An honest figure needs one more step: a panel that draws one program's menu and opens one indicator, thrown away afterwards.

## Limits

One virtual machine with a virtual graphics card; no real hardware, touch or tablet. Input methods, accessibility, screen sharing and screenshots through the portal, X11 programs with
menus, and long use were not tried. Not checked: Debian's bug pages on Wayfire.
