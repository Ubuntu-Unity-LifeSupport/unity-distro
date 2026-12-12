# compiz without GTK-NoCSD's crash handler (UNITY-20261202-001)

```yaml
task: UNITY-20261202-001
from: UNITY-20261129-003 (K2): GTK-NoCSD's crash handler re-executes a crashed compiz in parallel with unity7.service's Restart=on-failure
decision: May, 2026-12-12 20:33Z: "Да, согласен, для compiz не подгружать" (option 1: drop libgtk-nocsd from compiz's preload, after a VM check); refines the preload decision (b') of 2026-10-12
status: May chose option (d) at about 20:55Z (DECISIONS 2026-12-12, main f431ebf); design round 1 in DESIGN.md, to the Design Challenger
```

## Existing component (2026-12-12)

GTK-NoCSD 4.8 (`Source/GTK-NoCSD.c`, tag 4.8 = 0fcd023; read from the 4.8 orig tarball):

- **The crash handler.**
  - It is installed with the first GTK window processed (2195-2207): SIGSEGV, SIGABRT, SIGFPE, SIGILL and SIGBUS.
  - A watcher process re-runs the program through `ld.so` with `LD_PRELOAD` emptied (2236-2295, 164, 190-196).
  - Nothing in it knows about systemd units.
- **No clean per-program opt-out.**
  - `GTK_CSD=1`, the AppImage check, the hard-coded merengue/sbuild skip and the GNOME check all re-exec the process
    with `LD_PRELOAD` blanked (427-505, 286-296, 397-405).
  - `GTK_NOCSD_NO_GTK3` does the same when GTK appears (1077-1080).
- **compiz loads GTK 3 through the unity plugin** (unity Depends: libgtk-3-0t64).

## The VM check (target2, logs/01)

- **Apps launched from Unity inherit compiz's environment.** A marker variable given to unity7.service through a
  temporary drop-in appeared in LibreOffice (launched from the launcher) and in xterm (launched from the dash), together
  with compiz's `LD_PRELOAD`.
  - So taking libgtk-nocsd out of compiz's `LD_PRELOAD` also takes it from every app the user opens through Unity.
- **Separate finding: launched apps share compiz's cgroup.** Those apps run in unity7.service's own cgroup
  (`app.slice/unity7.service`), and the unit has `KillMode=control-group`.
  - `systemctl --user restart unity7.service` killed the xterm opened from the dash.
  - Restart=on-failure after a compiz crash stops the unit the same way.

## Options for C and May

- **(d) A small patch in our gtk-nocsd.** In compiz the library returns early in its constructor and does nothing: no
  hooks act, no crash handler is installed, and `LD_PRELOAD` is left as it is, so apps launched from Unity keep
  NoCSD. The library is still mapped into compiz.
- **Option 1 literally: a unity7.service drop-in, or a wrapper that filters `LD_PRELOAD`.** compiz and every app
  launched from Unity run without NoCSD.
