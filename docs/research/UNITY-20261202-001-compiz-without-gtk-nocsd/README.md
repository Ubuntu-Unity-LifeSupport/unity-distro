# compiz without GTK-NoCSD's crash handler (UNITY-20261202-001)

```yaml
task: UNITY-20261202-001
from: UNITY-20261129-003 (K2): GTK-NoCSD's crash handler re-executes a crashed compiz in parallel with unity7.service's Restart=on-failure
decision: May, 2026-12-12 20:33Z: "Да, согласен, для compiz не подгружать" (option 1: drop libgtk-nocsd from compiz's preload, after a VM check); refines the preload decision (b') of 2026-10-12
status: May chose option (d) at about 20:55Z (DECISIONS 2026-12-12, main f431ebf); design APPROVE with conditions (dc-round2.md); gtk-nocsd 4.8-1+unity7 built and tested on target2; Verifier PASS on de51f57 (verifier-de51f57.md); environment check strengthened (C's request) and rebuilt from 7287453 (same library), reinstall check on target2; Verifier re-checks of 3be7f2e and 7287453 PASS (verifier-7287453.md); a boot-series comparison with +unity6 for UNITY-20261212-023 before the gate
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

## gtk-nocsd 4.8-1+unity7 (2026-12-12)

**Source.** gtk-nocsd `b/UNITY-20261202-001` 7287453 (on the published +unity6 e42e03a):
- 80e1b38: `d/p/0003-do-nothing-in-compiz.patch`, plus the build-time test (`debian/tests-src/test-inert-loader.c`,
  `test-inert-plugin.c`, `run-inert.sh`, `debian/rules`);
- de51f57: the changelog;
- 3437e7d, 1a44e41, 3be7f2e, ff00a32, 7287453: the environment check from outside the process (`test-env-toucher.c`, `run-inert.sh`,
  `test-inert-plugin.c`, `debian/rules`) and its changelog lines. The patch is unchanged.

**Code** (DESIGN.md round 2 and conditions C1-C6):
- `GTKNoCSDIsInert()`: a cached tri-state with atomics, from the basename of `/proc/self/exe`.
- `GTKNoCSDNext()`: `RTLD_NEXT` first, then the owner library through `dlopen(RTLD_NOLOAD)`. A missing definition is
  reported once and never called.
- Every exported function passes straight on when inert:
  - 41 hooks use the `GTKNOCSD_PASS` macros;
  - `dlsym`, `g_object_new` and `gtk_show_about_dialog` have their own paths.
- The constructor returns after `GTKNoCSDInitDLSym(false)`, and `GTKNoCSDMagic` has a guard.
- Everything new is `static`, so the symbols file is unchanged.

**Build** (`build-unity7-7287453/`, `scripts/build_sbuild.py --task-id UNITY-20261202-001`): status successful, no
compiler warnings. This is the build for the gate. `build-unity7/` (de51f57) is the build tested in logs/02-07, and
`build-unity7-3be7f2e/` an intermediate one (logs/09-11); the library in all three debs is the same file (sha256
6cf84430…), only the build-time tests differ.
- Every build-time test passes: the dialog cases of 0001/0002, and the inert cases (G5, C5).
- G5 runs GTK 3 from a plugin loaded without `RTLD_GLOBAL`, as compiz loads it. In a process named compiz:
  - GTK_CSD and LD_PRELOAD as `run-inert.sh` exported them (GTK_CSD unset, LD_PRELOAD the library), compared from
    outside the process after every preloaded constructor has run and again after the GTK calls;
  - no SIGSEGV handler;
  - the titlebar left as set;
  - `g_module_symbol` gives GTK's own `gtk_window_present`;
  - "inactive in compiz" on stderr.
- The control under another name is active (`GTK_CSD=0`, the library's `gtk_window_present`); the script requires
  `GTK_CSD=0` there. The unpatched library would fail the compiz case the same way, since its constructor sets
  `GTK_CSD=0` in every process.
- A second control runs as compiz with `test-env-toucher.so` preloaded as well, whose constructor sets both
  variables; the script requires GTK-NoCSD's "inactive in compiz" line and both variables at the toucher's value
  (`GTK_CSD=touched`, `LD_PRELOAD=touched`), so a run that prints nothing fails.
- The first build of the new check (1a44e41, logs/08) failed in the compiz case with GTK_CSD=0. The cause was the
  test script: `LD_PRELOAD` was set on `timeout`, so the library was active in `timeout` and passed `GTK_CSD=0` on.
  3be7f2e preloads into the loader only. The Verifier's re-check of 3be7f2e found that the toucher control could
  pass when the child printed nothing; ff00a32 makes both controls require the changed values.

**Target2** (logs/02-07; live archive: unity +unity18, compiz-core 1:0.9.14.2+25.10.20250930-0ubuntu3; gedit 48.1 is
GTK 3, gnome-calculator 50.0 is GTK 4; cold cycle before each package):

| check | +unity6 (control: logs/03, 04) | +unity7 (logs/05-07) |
|---|---|---|
| G1: compiz, the GTK-NoCSD watcher, SIGSEGV | a watcher `ld-linux … libgtk-nocsd.so.0 /usr/bin/compiz` (child of compiz); SIGSEGV caught | no watcher of compiz; SIGSEGV not caught; "GTK-NoCSD: inactive in compiz" in unity7's journal at each start |
| G1b: uprobes `GTKNoCSDMagic`, `GTKNoCSDGetReferences` (full library path) across a restart of unity7 and use of the dash, launcher and a panel menu | Magic 2 hits and GetReferences 9747 hits in compiz | 0 hits in compiz; hits in other GTK processes (bamfdaemon, nemo-desktop, unity-panel-service) |
| G2: applications started from Unity | LibreOffice (launcher) in unity7's cgroup with libgtk-nocsd | gnome-calculator (dash) and LibreOffice (launcher) in unity7's cgroup with libgtk-nocsd in LD_PRELOAD and mapped; the calculator has Unity's server-side title bar (logs/shots) |
| G3: `kill -SEGV` to compiz | systemd restarts it (NRestarts 1); the new compiz gets a watcher again | only systemd restarts it (NRestarts 1); no watcher; the new compiz is inert again, its LD_PRELOAD still has libgtk-nocsd, and gedit started afterwards maps it |

**Reinstall checks** (target2 from Clean-2 on the live archive, then the deb, cold cycle, compiz at least 60 s old):
- 3be7f2e (logs/09-11, 21:56-22:03Z): deb ea2f15df…; dpkg -V clean; installed library 6cf84430…; SigCgt
  0000000100014003 (SIGSEGV not caught), no watcher of compiz, one "inactive in compiz" line in unity7's journal.
- 7287453, the gate build (logs/12-15, 22:11-22:20Z): deb 91a656ec…; dpkg -V clean; installed library 6cf84430…;
  SigCgt 0000000100014003, no watcher of compiz.
  - In this boot compiz crashed on its own, 13.6 s after systemd started unity7 (SIGSEGV at uptime 95.2 s, logs/15). Only systemd
    restarted it (NRestarts 1, a new compiz 3993 that printed "inactive in compiz" again, no watcher). This is the
    case the task is about, met for real once.
  - The crash is in Unity's panel: `PanelIndicatorEntryView::DrawEntryContent` (libunityshell) into
    `gtk_style_context_save_named` and GTK's CSS node code. No GTK-NoCSD frame is in frames 0-7 (logs/15), and no function the
    library exports lies on that path. It is reported to C as a separate defect; the core and its analysis are kept
    outside this repository.

**Cold-boot comparison for UNITY-20261212-023** (C's request before the gate; logs/16-19). target2 from Clean-2 on the
live archive; each boot a cold cycle (guest poweroff over ssh, power-off state confirmed, headless start). After
uptime 180 s and compiz at least 60 s old, `boot-check.sh` records compiz segfaults in the kernel log, unity7's
restarts and exits, and any watcher of compiz. A crash counts when the kernel ip is libgtk-3+0x141aea.

| version | boots counted | compiz crashes in that frame |
|---|---|---|
| +unity6 (live 4.8-1+unity6), logs/18 | 10 | 0 (a watcher of compiz every time) |
| +unity7 (7287453 deb), logs/19 | 10 | 2 (boots 4 and 8; only systemd restarted compiz, no watcher) |
| +unity7, all boots of this library incl. the reinstall checks | 12 | 3 |

- Not counted: +unity6 boot 4, where unity7.service never started (its start step was killed with status 143,
  then the restart limit), so compiz never ran (logs/18b). Also not counted: one boot by a guest reboot instead of a
  cold cycle (logs/17), which is not allowed on these machines and was stopped. No crash in that boot.
- Fisher's exact test: 0/10 against 2/10 gives p ≈ 0.47, and 0/10 against 3/12 gives p ≈ 0.22 (two-sided). The
  difference is not significant, and the data can neither show that +unity7 makes the crash more likely nor that it
  does not.
- Untested hypothesis: on +unity6 the library is active in compiz and hooks GTK object creation and widget calls.
  That changes timing and allocations, which may hide a use-after-free that exists in Unity in any case.
- C's decision (2026-12-13): the cause of UNITY-20261212-023 is found first; no gate for this task until then.

**Comparison again on top of the -023 fix** (unity 7.7.1+26.04.20260306-0ubuntu3+unity19, published 2026-12-13
19:30:45Z; logs/20-22). The method is the same as in logs/18-19: target2 from Clean-2 on the live stack, cold cycles
only, and boot-check after uptime 180 s with compiz at least 60 s old. The series was paused on May's word after +unity7
boot 1 (2026-12-13 ~20:20Z) and resumed 2026-12-14 04:42Z. After the resume, target2's NTP was confirmed synced before
any boot was counted.

| gtk-nocsd | cold boots | compiz crashes (any frame) | unity7 restarts | watcher of compiz |
|---|---|---|---|---|
| +unity6 (live), logs/20 | 10 | 0 | 0 | 10 of 10 |
| +unity7 (7287453 deb), logs/21 | 10 | 0 | 0 | 0 of 10 |

Before the fix, +unity7 crashed in the -023 frame in 2 of 10 cold boots (3 of 12 counting the single boots). On
+unity19 it crashed in none. The -023 fix removes the re-entry those crashes required (UNITY-20261212-023 card), so
there is no longer a defect that +unity7 could make more likely.

**Limitations:**
- The `GTK_CSD` check of C6 cannot tell anything on this system. `GTK_CSD=0` is already in the user manager's
  environment (`systemctl --user show-environment`), so compiz and every child have it whatever the library does
  (logs/07). That the inert library leaves the environment alone is shown by G5 in the gate build (7287453).
- The G5 control checks only that the library is active (`GTK_CSD=0`, its own `gtk_window_present`). It does not
  check the titlebar or the SIGSEGV handler, so those two inert checks have no positive counterpart in the same
  setup. G5 still fails on the unpatched library: the "inactive in compiz" line is missing and `g_module_symbol`
  gives the library's `gtk_window_present`.
- The GTK 3 control step of G1b (gedit started from the shell) produced no gedit hits in either run, and the cause
  was not investigated. The probes are shown to work by the hits in other GTK processes listed in the table.
- gedit is D-Bus activated (`session.slice/dbus.service`), so it is not a child of compiz. The GTK 3 child of compiz is
  LibreOffice; the GTK 4 one is gnome-calculator.
- In G3 the SEGV of compiz was sent with `kill`. A real crash took the same path in the 7287453 boot (logs/15).
