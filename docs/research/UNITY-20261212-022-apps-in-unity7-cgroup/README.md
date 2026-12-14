# UNITY-20261212-022: apps launched through Unity die with compiz

status: facts and design options ready for the DC; no code (C, 2026-12-14)

**Report.** It comes from UNITY-20261202-001, on stock unity:
- applications launched from the launcher or the dash run in the cgroup of `unity7.service`;
- `systemctl --user restart unity7.service` killed an xterm that had been launched from the dash.

**C's request.**
1. Measure on the live stack, after unity-session +unity5, which launch paths end up in which cgroup, and what a
   compiz SEGV does to the apps.
2. Check how GNOME handles this.
3. Write a design with options for the DC, including logout cleanup.

## Machine

target2 came from Clean-2 with the live Unity stack (setup.sh, setup.log):
- unity +unity19, unity-session +unity5, cinnamon-session +unity12, lightdm +unity2, libgtk-nocsd0 +unity7;
- ibus 1.5.34~rc2-1ubuntu0.1;
- GLib 2.88.0-1ubuntu0.1, systemd 259.5-0ubuntu3.4.

Launches were made the way a user makes them, with xdotool keys and clicks. Each census ran on a fresh cold boot, with
compiz at least 60 s old. Crashes used an ordinary `kill -SEGV` of compiz, as in UNITY-20261202-001.

## 1. Launch paths, cgroups, and a compiz crash (logs/01, logs/02)

`unity7.service`: `KillMode=control-group`, `Restart=on-failure`, `PartOf=graphical-session.target`, and
`TimeoutStopSec=15s` since +unity5. When compiz dies, the unit fails and its whole cgroup is stopped (SIGTERM, then
SIGKILL) before the restart. No per-process line is logged.

| launch path | where the app runs | after the compiz SEGV |
|---|---|---|
| launcher icon (LibreOffice Writer: oosplash, soffice.bin) | `app.slice/unity7.service` | **killed** |
| dash application result (xterm; mate-calc; Files, i.e. a new nemo process) | `app.slice/unity7.service` | **killed** (3 of 3) |
| an app opened by such an app (`gio open file` typed in the dash-launched xterm, giving LibreOffice Writer) | `app.slice/unity7.service`, inherited | **killed** |
| Alt+F2 command (`xterm -T altf2`) | `session.slice/dbus.service`, run by a dash scope daemon | survived |
| Ctrl+Alt+T (gnome-terminal, D-Bus activated) | `app-org.gnome.Terminal.slice/gnome-terminal-server.service` | survived |
| programs started inside gnome-terminal (an xterm and its children) | gnome-terminal's own `vte-spawn-*.scope` | survived (logs/02-census-C2-invalid.txt, an invalid run of the dash test that shows this path) |
| D-Bus-activated helpers (portals, permission store, dash scope daemons) | their own units in `session.slice` / `app.slice` | survived |

**Counts.**
- C1: 7 application processes in unity7.service, 0 survived; the 4 in other units survived. Transient image helpers
  (bwrap, glycin) are left out.
- C3: 8 application processes in unity7.service (mate-calc, xterm, LibreOffice, nemo and their helpers), 0 survived;
  the 7 D-Bus and portal helpers survived.

**Result.** Everything a user opens from Unity's launcher or dash, and everything those apps open in turn, lives and
dies with compiz. Since UNITY-20261202-001, a compiz crash restarts unity7 by design, so every such crash closes those
apps without saving. The same happens on any `systemctl --user restart unity7`.

Each fresh session has a new compiz, so at logout these apps are stopped with unity7 through
`PartOf=graphical-session.target`. Logout cleanup works today, at the price above.

## 2. How others do it (research subagent, 2026-12-14; sources in DESIGN.md)

- **GLib 2.88 does nothing by itself.** `GDesktopAppInfo` has no systemd code. It emits `launched` with the child pid
  (gdesktopappinfo.c 3157) and the D-Bus signal `org.gtk.gio.DesktopAppInfo.Launched`.
- **GNOME Shell 50** connects every launch context's `launched` signal to `gnome_start_systemd_scope(app_id, pid)`
  (shell-global.c 1176). That function lives in libgnome-desktop 44.5, gnome-systemd.c:
  - it calls `StartTransientUnit` with `app-gnome-<id>-<pid>.scope`, `PIDs=[pid]`, `CollectMode=inactive-or-failed`
    and a 1 s timeout;
  - the move happens after the spawn, so a child that forks before it stays behind. GNOME accepts this race.
- **Cinnamon** calls the same function from libcinnamon-desktop (cinnamon-global.c 1694).
- **KDE** starts `app-<id>@<uuid>.service` units, or scopes on systemd older than 250.
- **The helper is exported and already linked.** `gnome_start_systemd_scope` is exported by libgnome-desktop-3 44.5 in
  resolute (header `gnome-systemd.h`, behind `GNOME_DESKTOP_USE_UNSTABLE_API`). Unity already links gnome-desktop-3.0
  (CMakeLists.txt 247; libgnome-desktop-3-dev in debian/control), so no new dependency is needed.
- **Logout cleanup in GNOME.** gnome-session-common installs `app-gnome-.scope.d/override.conf` with
  `PartOf=graphical-session.target`, `TimeoutStopSec=5s` and `CollectMode=inactive-or-failed`.
  - **gnome-session-common is not installed on our stack** (checked on target2), so app scopes would have no
    PartOf and would outlive the session until the user manager exits.
- **`KillMode=process` on a compositor unit has no precedent.** LP #1632386 ("unity crash and respawn kills all
  windows", 2016) expired unfixed.

## 3. Design

See DESIGN.md.
