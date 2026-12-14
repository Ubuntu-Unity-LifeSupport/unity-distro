# UNITY-20261202-001: GTK-NoCSD does nothing in compiz (gtk-nocsd 4.8-1+unity7), design round 2

Agent B, 2026-12-12. Round 1 was REVISE (dc-round1.md); round 2 **APPROVE with conditions C1-C6** (dc-round2.md), applied
in code as listed at the end.

## Decision being implemented

- **May, 2026-12-12 20:33Z:** "Да, согласен, для compiz не подгружать" (option 1, after a VM check).
- **The VM check** (README, logs/01): applications started from Unity's launcher and dash inherit compiz's
  environment. Dropping libgtk-nocsd from compiz's `LD_PRELOAD` would therefore take NoCSD away from all of them.
- **May, about 20:55Z, through C:** "Согласен про компиз - вариант d". Patch our gtk-nocsd so that GTK-NoCSD does
  nothing inside compiz:
  - no crash handler, so no parallel re-exec next to unity7.service's Restart=on-failure;
  - no change to compiz's windows;
  - `LD_PRELOAD` untouched, so applications started from Unity keep NoCSD.
- **How this refines (b') of 2026-10-12:** that decision is the preload by path, `0644 + /usr/$$LIB` with Depends
  untouched. (b') is unchanged; the library is still preloaded into every process of the session, compiz included.
  Only its behaviour inside compiz changes.

## Facts (GTK-NoCSD 4.8, `Source/GTK-NoCSD.c`, tag 4.8 = 0fcd023)

- **The constructor** `GTKNoCSDInit` (419-518) does the following:
  - initialises `o_dlsym` (`GTKNoCSDInitDLSym(false)`);
  - saves argv and `/proc/self/exe` into `GTKNoCSDBinary` (30-86);
  - decides whether to disable itself;
  - sets `GTK_CSD=0`.
- **Every disable path re-execs** the process with `LD_PRELOAD` blanked (`GTKNoCSDInitDLSym(true)`, 395-405). The
  children then lose the library too, so none of them is usable here.
- **The library interposes 43 symbols.** They are listed in `GET_SYMBOLS`, 4042-4089. They are reached three ways:
  - by symbol interposition, as preloaded;
  - by its `dlsym` (4123-4130);
  - by its `g_module_symbol` (4093-4121), which hand out its own versions.
- **Most hooks are already plain pass-through when GTK is 2 or absent.** They call `GTKNoCSDGetReferences(true)`, then
  act only under `2 < GTKNoCSDGTKVersion`. compiz loads GTK 3 through the unity plugin, so they act there.
- **Several hooks act regardless of the GTK version:**
  - the GtkBuilder rewrites (3781-3925);
  - the header-bar title hooks (3136-3179);
  - `gtk_window_get_child`/`set_child`;
  - `gtk_widget_get_parent`;
  - the adw dialog hooks;
  - `gdk_window_get_frame_extents`;
  - `g_type_register_static(_simple)`.
- **The crash handler** is installed at the top of `GTKNoCSDMagic` (2195-2207), the first time a window is processed.

## Design (round 2)

One patch in our gtk-nocsd series: `0003-do-nothing-in-compiz.patch`.

1. **`static bool GTKNoCSDIsInert(void)`** (DC round 1, findings 4 and 5).
   - It caches a tri-state (unknown, yes, no) and on first use does its own `readlink("/proc/self/exe")`. It does not
     reuse `GTKNoCSDBinary`, because `GTKNoCSDSaveArguments` returns before the readlink when `cmdline` cannot be read.
   - The answer is yes when the basename is exactly `compiz`.
   - It is evaluated lazily, so the answer does not depend on constructor order. Hooks reached before `GTKNoCSDInit`
     get the right answer too.
   - A failed readlink gives "no", so the library behaves as today.
2. **`GTKNOCSD_PASS(Name, ...)` at the very top of every exported hook**, before `GTKNoCSDGetReferences` and before
   anything else (findings 1 and 2).
   - When inert, it resolves the real function lazily with `o_dlsym(RTLD_NEXT, "<name>")` into a `static` pointer
     inside the hook, and returns the call through it.
   - This is independent of the GTK version and of the `o_` pointers. It chains to a later preload, such as
     unity-gtk4-menu, and never calls GetReferences, so in compiz nothing is `dlopen`ed (libhandy), no
     `*_get_type()` runs and nothing is printed.
   - `o_dlsym` itself comes from `GTKNoCSDInitDLSym(false)`, which only resolves dlsym through glibc's versioned
     lookup (386-394). Its unload branch is never taken in inert mode.
   - It covers every symbol in `GET_SYMBOLS` (4042-4089) and every other exported definition. The list is checked
     with `nm -D --defined-only` on the built library against the macro's uses.
   - **Hooks with no original to call** (the re-implemented ones):
     - `gtk_builder_add_from_file`, `gtk_builder_add_from_resource`, `gtk_builder_new_from_{string,resource,file}`:
       they get their real GTK functions through `RTLD_NEXT` like the others. GTK has them all; only GTK-NoCSD's `o_`
       table lacked them.
     - `g_object_new`: inert, it forwards to `g_object_new_valist`/`g_object_new_with_properties` resolved through
       `RTLD_NEXT`, before `GTKNoCSDHooker()` and the `GTKNoCSDGTKGObject` latch.
     - The three `*_set_decoration_layout` hooks are empty bodies today. Inert, they call the real function.
     - `gtk_show_about_dialog` cannot forward a variadic list. Inert, it creates the dialog with the real
       `gtk_about_dialog_new` (`RTLD_NEXT`, not the hooked one), sets the properties with the real
       `g_object_set_valist`, keeps GTK 3's `response` → close connection (`GTKNoCSDAboutClose`, 3517-3521) and
       presents it with the real `gtk_window_present`. It differs from GTK only in not caching the dialog per parent
       (finding 6). compiz and unity are not known to call it.
     - `dlsym` and `g_module_symbol`: inert, they return the next definition without `GET_SYMBOLS`. Limitation
       (finding 7): `RTLD_NEXT` requested through our `dlsym` resolves relative to libgtk-nocsd, not to the real
       caller. That is not new, and compiz is not known to use it. It is documented, not claimed transparent.
3. **`GTKNoCSDMagic` returns 0 at its first line when inert,** as a second guard, so no crash handler can be installed
   in compiz.
4. **The constructor, when inert** (finding 3): it calls `GTKNoCSDInitDLSym(false)` and returns. It does not touch
   environ: no `GTK_CSD`, no `GTK-NoCSDAppImage`, no `LD_PRELOAD`. A user's `GTK_CSD=1` opt-out therefore still reaches
   applications started from Unity, as today. It prints one line to stderr: "GTK-NoCSD: inactive in compiz".
5. **Symbols** (finding 5): the helper, the cache and the per-hook pointers are `static`, so
   `debian/libgtk-nocsd0.symbols` does not change and `DPKG_GENSYMBOLS_CHECK_LEVEL=4` passes. Exported hooks keep their
   names.

0001/0002 are not touched. The macro sits above their code (finding 8).

In every other process the cost is one cached branch per hook call.

### Why not the alternatives

- **A unity7.service drop-in or a wrapper that filters `LD_PRELOAD`:** applications started from Unity lose NoCSD
  (logs/01).
- **`GTK_CSD=1` on unity7.service:** the library re-execs compiz with `LD_PRELOAD` blanked and passes `GTK_CSD=1`
  down.
- **A central switch (spoofing the GTK version):** it leaves the GTK 3 `o_` pointers NULL (1154-1270). It does not
  gate `gtk_window_set_titlebar` (Magic with no version gate, 3079), the builder hooks or the header-bar hooks. Magic
  installs the crash handler whatever the version (2195). (DC round 1, answer 2.)

## Identity (DC round 1, answer 1; the coordinator's wrapper question)

An exact match on the basename of `/proc/self/exe`, with no argv[0] fallback. argv[0] is set by the caller, so a
fallback could make any application inert.

| case | `/proc/self/exe` | caught |
|---|---|---|
| unity7.service, `ExecStart=/usr/bin/compiz` | `/usr/bin/compiz` | yes |
| `unity --replace` (`compiz --replace`) | `/usr/bin/compiz` | yes |
| a selector that execs compiz | `/usr/bin/compiz` | yes |
| a shell wrapper itself | `/usr/bin/dash` | no; it is not GTK |
| a `compiz.real` behind a wrapper | `…/compiz.real` | no |
| under valgrind | the tool binary | no; acceptable |

- On target2, `/usr/bin/compiz` is the ELF itself, and the running process's exe and argv[0] are both
  `/usr/bin/compiz`.
- `compiz-profile-selector` is an ExecStartPre bash script that does not exec compiz.
- `/usr/bin/compiz-decorator` is a separate script, and gtk-window-decorator a separate binary; both stay matched by
  exact name only.
- A missed wrapper shows in G1 as a missing "inactive in compiz" line.

## Tests (target2, a 4.8-1+unity7 build over the live stack)

| # | test |
|---|---|
| G1 | compiz under unity7.service, after the dash, the launcher and a panel menu have each been opened once. The journal has "GTK-NoCSD: inactive in compiz". `readlink /proc/<pid>/exe` and the cmdline are recorded. There is no watcher process. compiz's `LD_PRELOAD` still holds libgtk-nocsd, and its environ has no `GTK_CSD` that the library added |
| G1b | "no change to compiz's windows": passive bpftrace uprobes on `libgtk-nocsd.so.0:GTKNoCSDMagic` and `:GTKNoCSDGetReferences`, filtered `/pid == <compiz>/` (no `-p`), while the dash, the launcher and the panel menus are used: zero hits. Control: the same probes hit in a GTK 3 application |
| G2 | a GTK 3 application (gnome-calculator) and a GTK 4 one (gnome-text-editor), each started from the launcher or dash: NoCSD active (no client-side title bar, on a screenshot); `LD_PRELOAD` with libgtk-nocsd inherited |
| G3 | `kill -SEGV` to compiz: only systemd's Restart=on-failure brings compiz back, with no second compiz from a watcher (the journal and the process list). The restarted compiz's `LD_PRELOAD` still holds libgtk-nocsd, and an application started after the restart has NoCSD |
| G4 | regressions: panel, launcher and dash work; GTK 3 and GTK 4 applications started from a terminal keep NoCSD; the package's own tests (including 0001/0002's popped-out AdwDialog cases) pass at build time |
| G5 | mandatory build-time or target test. A small GTK 3 test binary is copied to `$tmp/compiz` and run under Xvfb with the built library preloaded. Checked: `sigaction(SIGSEGV, NULL, &a)` is still the default after a window is shown; the window's child is not GTK-NoCSD's box; `LD_PRELOAD` and `GTK_CSD` are unchanged; the stderr line is printed. The same binary under another name is the control |

## Questions for the Challenger (round 2)

1. Is lazy `RTLD_NEXT` resolution from inside our library correct for every hook, given that libgtk-nocsd is preloaded
   first? It should find GTK's definition, or unity-gtk4-menu's for the two symbols that library also interposes.
2. Is the inert `gtk_show_about_dialog` path complete?
3. Are G1b and G5 enough to show "does nothing"?

## Conditions of the APPROVE (dc-round2.md), applied in code

- **C1. `GTKNoCSDNext(name, self, owners)`.** It tries `o_dlsym(RTLD_NEXT)` first. If that finds nothing or finds
  itself, it falls back to `dlopen(owner, RTLD_LAZY|RTLD_NOLOAD)` and `o_dlsym(handle)`, keeping the handle open.
  - Owners by prefix:
    - `gtk_` → libgtk-3.so.0, then libgtk-4.so.1;
    - `gdk_` → libgdk-3.so.0;
    - `hdy_` → libhandy-1.so.0;
    - `adw_` → libadwaita-1.so.0;
    - `g_type_*` and `g_object_*` → libgobject-2.0.so.0;
    - `g_module_symbol` → libgmodule-2.0.so.0.
  - If nothing is found, it never calls NULL: one stderr line, and a return of 0, NULL or nothing.
  - The reason: compiz opens its plugins without `RTLD_GLOBAL`, so GTK is local to libunityshell.
- **C2. Thread safety and early hooks.** The macro calls `GTKNoCSDInitDLSym(false)` when `o_dlsym` is NULL. The
  tri-state and the per-hook pointers use `__atomic_load_n` and `__atomic_store_n`.
- **C3. The inert `gtk_show_about_dialog`.** Every GTK call goes through `GTKNoCSDNext`, and its own response callback
  calls the real `gtk_widget_destroy`. Under GTK 4 it uses `gtk_window_set_hide_on_close(TRUE)` instead. It uses no
  `o_` pointer at all.
- **C4. Where the macro goes.** On every exported function that does not start with `GTKNoCSD`: the 43 in
  `GET_SYMBOLS` plus `dlsym`, 44 in all. Inert `dlsym` returns `o_dlsym(Handle, Name)`.
- **C5. G5 loads GTK the way compiz does.** The test executable named `compiz` links only libdl and `dlopen`s a GTK 3
  test plugin `RTLD_NOW` without `RTLD_GLOBAL`. The plugin calls:
  - `gtk_window_present`, `gtk_widget_show_all`, `gtk_window_set_titlebar`;
  - `gtk_builder_new_from_string`, `gtk_about_dialog_new`;
  - `gdk_window_get_frame_extents`;
  - `g_object_new`, `g_module_symbol`.

  It is built in `execute_after_dh_auto_test` and copied, not symlinked. The control is the same binary under another
  name.
- **C6. G1 and G1b.**
  - The `GTK_CSD` check reads the environ of an xterm launched from the dash: no `GTK_CSD`, where today it has 0.
  - The uprobes use the full library path, are attached before `systemctl --user restart unity7.service` and are
    filtered by comm `compiz`.
  - The SEGV bit of `SigCgt` is compared between the old package and the new one.
  - The readlink result is NUL-terminated at its length; a " (deleted)" suffix leaves the flag false.
