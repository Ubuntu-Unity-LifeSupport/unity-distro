# Design Challenger, round 1 (2026-12-12)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 1, the GTK-NoCSD 4.8 source and our packaging.

VERDICT: REVISE

The shape is right: a flag set from `/proc/self/exe`, an early return in the hooks, a guard in Magic, and `LD_PRELOAD` left alone. Five things must change before code.

**Blocking**

1. **Several hooks have no `o_` pointer to pass through, so step 2 can't be done as written.**
   - Five of the six builder hooks have no original pointer at all: `gtk_builder_add_from_file`, `gtk_builder_add_from_resource` and `gtk_builder_new_from_{string,resource,file}` (3781-3925). Only `o_gtk_builder_add_from_string` and `o_gtk_builder_new` exist. These hooks re-implement GTK, and `add_from_file` even calls `chdir()` (3880-3903).
   - `g_object_new` (3554) is re-implemented. Its body matches GObject's own code, so it is safe only if the inert return comes before `GTKNoCSDHooker()` (3596-3599) and before the `GTKNoCSDGTKGObject` latch.
   - The three `*_set_decoration_layout` hooks (3127-3134) are empty bodies. They never call GetReferences, so "right after the existing GetReferences call" has nowhere to go.
   - `gtk_show_about_dialog` (3502) calls no GetReferences either. It reads `GTKNoCSDGTKVersion` only after its own call to the hooked `gtk_about_dialog_new`.
   - **Required:** an inert check at the very top of every exported hook, before GetReferences. It resolves the real function lazily with `o_dlsym(RTLD_NEXT, "<name>")` into a static pointer inside the hook (one macro). This is independent of the GTK version and of `o_` loading. It also chains correctly to a later preload, such as unity-gtk4-menu, which the `dlopen` handle used by GetReferences skips.

2. **GetReferences itself does things, so returning after it is not "does nothing" (966-1300).**
   - It `dlopen`s `libhandy-1.so.0` into compiz (1257), running its constructors. If libhandy is missing, it prints "LibHandy not found" on stdout.
   - It calls about 20 `*_get_type()` functions (1281-1298), registering types including Hdy ones.
   - It prints "dlsym failed" for missing symbols.
   - It can `exit(EXIT_FAILURE)` (850-855) or re-exec when `NO_GTK3` is set (1077-1080).
   - **Required:** the inert path never calls GetReferences. The top-of-hook macro from finding 1 achieves this.

3. **Inert mode must not overwrite `GTK_CSD` (constructor, 510).**
   - The upstream README (141) says `GTK_CSD=1` disables the library. Today, with that set, compiz re-execs without the preload, and Unity-launched apps inherit `GTK_CSD=1`.
   - With the design, compiz overwrites it to 0, and every app it starts gets the preload plus `GTK_CSD=0`. The user's opt-out is silently lost.
   - On X11, GTK3 treats `GTK_CSD=0` the same as unset, so compiz gains nothing from it. Children set it themselves in their own constructors.
   - **Required:** in inert mode, do not touch environ at all. The `GTK-NoCSDAppImage` setenv (461) is already skipped.

4. **The flag must be evaluated lazily, not only in the constructor.**
   - The library has no `DT_NEEDED` on glib (the Makefile links nothing), so constructors of compiz's own libraries (gobject, glibmm) can run before `GTKNoCSDInit`. Hooks such as `g_type_register_static` and `dlsym` are then reached with the flag still false.
   - Today's behaviour there is benign, but the property should not depend on constructor order.
   - **Required:** one `GTKNoCSDIsInert()` with a cached tri-state that does its own `readlink("/proc/self/exe")`. Do not reuse `GTKNoCSDBinary`: `GTKNoCSDSaveArguments` returns before reaching the readlink if reading `cmdline` fails (42-44).

5. **Symbols file: the build will fail on any new exported symbol.**
   - `DPKG_GENSYMBOLS_CHECK_LEVEL=4` (debian/rules) fails the build on new symbols, and everything in this library is exported.
   - **Required:** make the flag, the helper and the per-hook pointers `static`, or add them to `debian/libgtk-nocsd0.symbols` with `4.8-1+unity7~`.

**Non-blocking**

6. **`gtk_show_about_dialog` (design question 3).** The variadic arguments can't be forwarded, and GTK has no `va_list` variant of this function.
   - Falling back to the re-implemented path is acceptable if it calls `o_gtk_about_dialog_new` directly, not the hooked function.
   - On GTK3 it must keep the `response` → close connection (3517-3521, `GTKNoCSDAboutClose`). GTK3's real `gtk_about_dialog_new` does not close on response; `gtk_show_about_dialog` adds that itself. Dropping "every NoCSD step" would leave a dead Close button.
   - It differs from GTK only in not caching the dialog per parent. compiz/unity are not known to call it.

7. **`dlsym` cannot be fully transparent while it is interposed.** `o_dlsym(RTLD_NEXT, …)` called from inside our hook resolves "next" relative to libgtk-nocsd, not the real caller (4123-4130). This is not new, and compiz is not known to use `RTLD_NEXT`. Document it rather than claim full pass-through.

8. **0001/0002 don't conflict.** They only extend `adw_dialog_present`/`adw_dialog_force_close` bodies after GetReferences, plus static helpers. A top-of-hook macro sits above their code. 0002's hunk context at 3541 shifts but applies.

9. **Tests.**
   - **No test shows "no change to compiz's windows".** Add a passive bpftrace uprobe on `libgtk-nocsd.so.0:GTKNoCSDMagic` and `:GTKNoCSDGetReferences`, filtered by `/pid == <compiz>/` (no `-p`), while opening the dash, launcher and panel menus. Expect zero hits.
   - **G5 is feasible and should be mandatory.** Copy a small GTK3 test binary to `$tmp/compiz` and run it under Xvfb with the built library preloaded. Assert four things: `sigaction(SIGSEGV, NULL, &a)` is still the default; the window's child is not GTKNoCSD's box; `getenv("LD_PRELOAD")` and `GTK_CSD` are unchanged; the stderr line is printed. Run the same binary under another name as the control.
   - **G1:** record `readlink /proc/<pid>/exe` and `/proc/<pid>/cmdline`, and check after the dash has been opened once. The watcher is forked only when the first window goes through Magic.
   - **G3:** fine as a plain `kill -SEGV`. Also check that the systemd-restarted compiz's `LD_PRELOAD` still holds libgtk-nocsd, and that an app launched after the restart has NoCSD.

**Answers to the design's three questions**

1. **Identity (including the coordinator's wrapper question).** An exact match on the basename of `/proc/self/exe` is right and enough. Don't add an argv[0] fallback.

   | Case | `/proc/self/exe` | argv[0] | Caught? |
   |---|---|---|---|
   | unity7.service | `/usr/bin/compiz` | `/usr/bin/compiz` (logs/01) | yes |
   | `unity --replace` | `/usr/bin/compiz` | `compiz` | yes |
   | compiz-manager or fusion-icon style selector that execs compiz | `/usr/bin/compiz` | — | yes |
   | Shell wrapper: the shell itself | `/usr/bin/dash` | `/usr/bin/compiz` | no, correctly (not GTK) |
   | Shell wrapper: the exec'd `compiz.real` | `…/compiz.real` | whatever the wrapper passes | no — argv[0] only helps with `exec -a compiz` |
   | Crash-handler re-exec | `ld.so` | — | doesn't happen in inert mode |
   | Under valgrind | the valgrind tool binary | `compiz` | no (acceptable) |

   - argv[0] is set by the caller, so a fallback could make any app inert. That only costs it NoCSD, but it buys nothing reliable.
   - Resolute ships no wrapper; still confirm on target2 that `/usr/bin/compiz` is the ELF itself (`readlink` of exe, `dpkg -S`).
   - A missed wrapper shows as a missing "inactive in compiz" line in G1.
   - gtk-window-decorator is a separate binary and must stay matched by exact name only.

2. **Shape.** A per-hook early return is right, but at the top of each hook with lazy `RTLD_NEXT` resolution (finding 1), plus the Magic guard. A central switch doesn't work: spoofing version 2 or -1 leaves the GTK3-only `o_` pointers NULL (1154-1270). It also doesn't gate `gtk_window_set_titlebar`, which calls Magic with no version gate (3079), or the builder and header-bar hooks. And Magic installs the crash handler regardless of version (2195).

3. **Variadic hook.** Safe with the conditions in finding 6.
