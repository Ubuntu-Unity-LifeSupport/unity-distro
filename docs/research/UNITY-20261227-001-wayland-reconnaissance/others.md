# Who else, and which base: the table

State of 2026-12-27; "seen" = in the trial of 2026-12-28 ([trial.md](trial.md)). **Checked** = read by us today in the archive index, the source or the project's own page. The other
statements were read by a helper and not checked a second time.

## Compositors that could carry a Unity session

| | Wayfire | Mir (MirAL) | labwc | Polo | KWin |
|---|---|---|---|---|---|
| Language, licence | C++, MIT | C++ library, GPL 2 or 3 | C, GPL-2.0 | Vala and C on libweston 16, GPL-3.0-or-later (checked) | C++ and QML, GPL (*) |
| Newest release | 0.11.0, July 2026 | 2.32.0, December 2026 | 0.20.3, October 2026 | 1.2.1, 2026-12-10; first one in November 2026 (checked) | 6.8.4 (*) |
| Ubuntu 26.04 (checked) | 0.10.0, universe | 2.25.2, main | 0.9.3, universe | none; its README has build steps for 26.04 | 6.6.7, universe |
| Ubuntu 26.10 (checked) | **none** | 2.28.0 | 0.20.1 | none | 6.7.5 |
| Debian (checked for Wayfire) | orphaned, one intent to adopt, not in testing | maintained | maintained | none | maintained (*) |
| Who uses it | MATE's experimental session | Lomiri; Miriway | Ubuntu Budgie 26.04, Raspberry Pi OS | MATE's plan for its Wayland session | KDE Plasma; LXQt can use it (*) |
| How one adds to it | C++ plugins | one writes the compositor | not foreseen: no custom IPC, no animations (checked) | no plugin interface found | effects and scripts; C++ plugins are tied to each version (*) |
| Panel protocol (layer-shell) | yes | yes (checked) | yes | yes | yes (seen) |
| Lock protocol (ext-session-lock) | yes, a plugin | yes (checked) | yes | not looked up | none (seen) |
| Global menu: address of a window's menu | 0.11 yes, KDE's and GTK's; 0.10 no (checked) | none in the list of protocols (checked) | none | its own protocol (checked) | KDE's only: Qt yes, GTK no (seen) |
| Input methods | v1; v2 behind an option | v1 and v2 (checked) | v2 | not looked up | its own protocol; text-input v1 to v3 for programs (seen) |

(*) = lead from the paper review named in the README, not checked again.

## Desktops on the way

| Desktop | Where it is | What it means for us |
|---|---|---|
| MATE | Wayland session experimental, on Wayfire now, on Polo later; panel and settings daemon being ported (GTK3, C) | nearest to our code: gnome-settings-daemon's old line, GTK3 panel, global menu |
| Budgie | Ubuntu Budgie 26.04 is Wayland only, on labwc | shows that a GTK3 desktop can ship this way; 10.x is in maintenance |
| Xfce | own compositor xfwl4 (Rust) in the 4.22 preview, not recommended for daily use | little code to take |
| Cinnamon | Wayland no longer called experimental, X11 the default | shell and compositor are one piece; little to take |
| COSMIC | own compositor (Rust), shipped by Pop!_OS | little to take |
| Lomiri | on Mir, in Ubuntu's archive | the old Unity 8; Qt/QML, shares no code with Unity 7 |
| Ayatana indicators | library and services in the archive, used by MATE, Xfce, Budgie, Lomiri | the living branch of our indicators |

## Not known

Recent activity and number of people of each project; quality of Xwayland in each; open serious bugs; why Wayfire left Ubuntu
after 26.04; whether Wayfire builds in Debian today.
