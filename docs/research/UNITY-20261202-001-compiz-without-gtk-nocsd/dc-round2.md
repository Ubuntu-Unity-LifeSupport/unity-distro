# Design Challenger, round 2 (2026-12-12)

An ephemeral general-purpose subagent, read-only, with DESIGN.md round 2, dc-round1.md, the GTK-NoCSD 4.8 source, our packaging, compiz's source and unity-gtk4-menu.

VERDICT: APPROVE, with conditions C1 to C6 below. C1 is required: without it the design would crash compiz. All six can be written as rules in the code, so a third design round isn't needed.

**Round 1 findings in round 2**
- 1 and 2 are fixed by the top-of-hook macro, but the `RTLD_NEXT` part has a flaw (C1).
- 3, 4, 5, 7 and 8 are fixed.
- 6 is only partly fixed (C3).
- 9 is mostly fixed (C5, C6).

**Findings**

1. **C1 (required): `RTLD_NEXT` won't find GTK in compiz.**
   - compiz opens its plugins with `dlopen(file, RTLD_NOW)`, without `RTLD_GLOBAL` (`packages/compiz/src/plugin.cpp:161-168`; `RTLD_GLOBAL` is only added under `#ifdef DEBUG`).
   - GTK 3, GDK and libhandy come in as dependencies of libunityshell, so they sit in its local scope, not the global one. libunityshell's calls still go to our hooks, because the preloaded library is first in the global scope.
   - `o_dlsym(RTLD_NEXT, "gtk_…")` searches only the global scope after libgtk-nocsd, so it can return NULL. The inert path would then call NULL on the first GTK hook.
   - Upstream already works around this: it never uses `RTLD_NEXT` for GTK. It opens libraries by soname (`GTKNoCSDGetLibrary`, 845-856; 974, 1032, 1037, 1223, 1261) and only probes with `RTLD_NEXT` (1066).
   - **Rule: one static `GTKNoCSDNext(name, self, owners[])` helper.**
     - First try `o_dlsym(RTLD_NEXT, name)`.
     - If that is NULL or equals `self`, open each owner with `dlopen(owner, RTLD_LAZY|RTLD_NOLOAD)` and use `o_dlsym(handle, name)`. Keep the handle open.
     - Owners by prefix: `gtk_` → libgtk-3.so.0, then libgtk-4.so.1; `gdk_` → libgdk-3.so.0; `hdy_` → libhandy-1.so.0; `adw_` → libadwaita-1.so.0; `g_type_*`/`g_object_*` → libgobject-2.0.so.0; `g_module_symbol` → libgmodule-2.0.so.0.
     - A handle lookup searches only the owner and its dependencies, so it can never return a preloaded copy (same reasoning as `unity-gtk4-menu.c:2329-2340`).
     - If everything fails, never call NULL: print one stderr line and return 0/NULL (void hooks just return).
   - LD_PRELOAD order is fine both ways:
     - libgtk-nocsd first: our `RTLD_NEXT` reaches unity-gtk4-menu's `g_module_symbol`, which chains on to GLib's.
     - unity-gtk4-menu first: its `next_symbol` (dlvsym-obtained glibc dlsym, 2341-2360) reaches ours, and ours reaches GLib, or the owner fallback.
     - No loop either way, because each side checks against itself.
   - `o_dlsym` is glibc's own dlsym, found by scanning libc's dynsym (`GTKNoCSDGetDLSym`, 316-366). So `RTLD_NEXT` counts from libgtk-nocsd, even if the call is a tail call from a static helper.

2. **C2: initialise `o_dlsym` inside the macro.**
   - Design step 2 says `o_dlsym` "comes from `GTKNoCSDInitDLSym(false)`", meaning the constructor. But the point of lazy evaluation (round 1, finding 4) is that hooks can run before `GTKNoCSDInit`, and `o_dlsym` is NULL then.
   - **Rule:** the macro calls `GTKNoCSDInitDLSym(false)` when `o_dlsym == NULL`.
   - Correct the claim that "its unload branch is never taken in inert mode": `o_dlsym == NULL` still re-execs with `LD_PRELOAD` blanked (397-405). That is the same as today and only happens without glibc.
   - **Rule:** the tri-state flag and the per-hook pointers use `__atomic_load_n`/`__atomic_store_n`. compiz has GDBus and other threads calling `g_object_new` and `g_type_register_static`.

3. **C3: the inert `gtk_show_about_dialog` path is incomplete.**
   - `GTKNoCSDAboutClose` (2832-2835) calls `o_gtk_widget_destroy`, which is NULL in inert mode, so the Close button would crash.
   - The path also uses `o_gtk_window_set_modal`, `o_gtk_window_set_transient_for` and `o_gtk_window_set_destroy_with_parent`, plus `g_signal_connect`, which expands to `o_g_signal_connect_data` (795). All are NULL in inert mode.
   - **Rule:**
     - Resolve each of these through `GTKNoCSDNext`.
     - Use its own static response callback, which calls the real `gtk_widget_destroy`.
     - If libgtk-4 is the loaded GTK, call `gtk_window_set_hide_on_close(TRUE)` instead of connecting `response`.
     - Never call `GTKNoCSDAboutClose` or any other `o_` pointer.

4. **C4: which symbols get the macro.**
   - `nm -D --defined-only` also lists every `GTKNoCSD*` function and every `o_*` variable; everything in the library is exported.
   - **Rule:** the macro goes on every defined function that doesn't start with `GTKNoCSD`. That is the 43 in `GET_SYMBOLS` plus `dlsym`, so 44.
   - Inert `dlsym` returns `o_dlsym(Handle, Name)` directly, not a resolution of "dlsym" through `RTLD_NEXT`.

5. **C5: G5 as written can't catch C1.**
   - The test binary links GTK directly, so GTK is in the global scope.
   - **Rule:** the `compiz`-named test executable links only libdl. It loads a test plugin `.so` (built against gtk+-3.0) with `dlopen(RTLD_NOW)`, no `RTLD_GLOBAL`. From inside the plugin it calls at least these hooks:
     - `gtk_window_present`, `gtk_widget_show_all`, `gtk_window_set_titlebar`;
     - `gtk_builder_new_from_string`, `gtk_about_dialog_new`;
     - `gdk_window_get_frame_extents`;
     - `g_object_new`, `g_module_symbol`.
   - Build it with `$(CC)` in `execute_after_dh_auto_test`, next to the existing `test-gtk3-dialog-parent` (debian/rules); xvfb is already in Build-Depends. Copy it to `$tmp/compiz` with `cp`, not a symlink (`/proc/self/exe` follows symlinks).
   - Keep the four round 1 asserts, and run the same binary under another name as the control.

6. **C6: G1, G1b and the readlink.**
   - G1 can't detect the library's `setenv` by reading `/proc/<compiz>/environ`, which shows only the environment compiz was started with. **Rule:** check `/proc/<pid>/environ` of an xterm launched from the dash instead. It must have `LD_PRELOAD` with libgtk-nocsd and no `GTK_CSD`; today it shows `GTK_CSD=0`.
   - G1b works without a dbgsym. `GTKNoCSDMagic` and `GTKNoCSDGetReferences` are not static: they are exported (`libgtk-nocsd0.symbols`, lines 104 and 67), so they stay in `.dynsym` after stripping.
     - **Rule:** probe by full path, `uprobe:/usr/lib/x86_64-linux-gnu/libgtk-nocsd.so.0:GTKNoCSDMagic`.
     - **Rule:** attach the probes before `systemctl --user restart unity7.service`, filtered by comm `compiz`, so startup is covered.
     - The GTK 3 control is needed, because LTO with `-Bsymbolic-functions` could inline the calls.
   - **Add:** compare the SEGV bit of `/proc/<compiz>/status` `SigCgt` between the current package and the new one.
   - **Rule for the readlink:** NUL-terminate at the returned length. Treat a " (deleted)" suffix as part of the name; inert stays false, as today.

**Checked and fine**
- **Early return in the constructor:** there is only one constructor (415) and no destructor. `atexit(GTKNoCSDExit)` is registered only in the crash-handler path (2305). `GTKNoCSDArguments`, `GTKNoCSDBinary` and `GTKNoCSDTheme` are read only after GetReferences or in Magic, and neither runs in inert mode. So the early return is safe. `GTKNoCSDMain` only runs when the library is executed directly.
- **`g_object_new` inert path:** correct as described. It mirrors GObject's own code (3560-3568) and comes before `GTKNoCSDHooker` and the latch. gobject is very likely in the global scope (compiz core links glibmm-2.4, `CMakeLists.txt:129`), but it still goes through C1's fallback.

**Answers to the design's questions**
1. Correct only with the owner fallback from C1. `RTLD_NEXT` alone fails for GTK, GDK and Hdy in compiz, because they are loaded as `RTLD_LOCAL` plugin dependencies. With C1 it works in both LD_PRELOAD orders, and unity-gtk4-menu's `g_module_symbol` is still reached.
2. Not complete. With C3 it is.
3. Enough with C5 (G5 has to load GTK `RTLD_LOCAL`, the way compiz does) and C6 (G1b run across the compiz restart, plus `SigCgt` and the child-environ checks).
