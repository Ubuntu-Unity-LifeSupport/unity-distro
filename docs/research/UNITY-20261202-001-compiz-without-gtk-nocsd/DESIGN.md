# UNITY-20261202-001: GTK-NoCSD does nothing in compiz (gtk-nocsd 4.8-1+unity7), design round 1

Agent B, 2026-12-12. No code yet.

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

## Design

One patch in our gtk-nocsd series, `0003-do-nothing-in-compiz.patch`:

1. **`bool GTKNoCSDInert`.** The constructor sets it, after `GTKNoCSDSaveArguments()`, when the basename of
   `GTKNoCSDBinary` (`/proc/self/exe`) is `compiz`.
   - When inert, the constructor skips the AppImage, merengue/sbuild and GNOME checks and never calls
     `GTKNoCSDInitDLSym(true)`. It reads none of the `GTK_NOCSD_*` variables.
   - It still sets `GTK_CSD=0`, as today. Applications that compiz starts already inherit that value, and they set
     it themselves anyway.
   - `LD_PRELOAD` is never touched.
2. **Every exported hook passes straight through when inert.** Each one checks the flag right after its existing
   `GTKNoCSDGetReferences(...)` / `GTKNoCSDInitDLSym(false)` call and returns the original's result through the `o_`
   pointer that call has just loaded:
   - `dlsym` and `g_module_symbol` return the next definition without `GET_SYMBOLS`, so introspected callers also get
     the real functions;
   - `g_object_new` returns the object it has created without the window check;
   - the variadic hooks (`gtk_show_about_dialog`) fall back to the code path that already re-implements GTK, minus
     every GTK-NoCSD step. The DC is asked to check this one in particular.
3. **`GTKNoCSDMagic` returns 0 at its first line when inert,** as a second guard. Nothing reaches it when the hooks
   return early, but this makes it certain that no crash handler is ever installed in compiz.
4. **Logging:** a single line to stderr in the constructor, "GTK-NoCSD: inactive in compiz", so the journal of
   unity7.service shows it.

In every other process the cost is one branch per hook call.

### Why not the alternatives

- **A unity7.service drop-in or a wrapper that filters `LD_PRELOAD`:** applications started from Unity lose NoCSD
  (logs/01).
- **`GTK_CSD=1` on unity7.service:** the library re-execs compiz with `LD_PRELOAD` blanked and passes `GTK_CSD=1`
  down, so the children lose NoCSD.
- **Guarding only `GTKNoCSDMagic`:** this removes the crash handler, but the builder, header-bar and type-registration
  hooks would still act in compiz. That is not "does nothing".

## Tests (target2, a 4.8-1+unity7 build over the live stack)

| # | test |
|---|---|
| G1 | compiz under unity7.service: the journal has "GTK-NoCSD: inactive in compiz"; no watcher process (no `ld.so … compiz` child); compiz's `LD_PRELOAD` still contains libgtk-nocsd |
| G2 | a GTK 3 application (gnome-calculator) and a GTK 4 one (gnome-text-editor), each started once from the launcher or dash: NoCSD active in them (no client-side title bar, checked on a screenshot), `LD_PRELOAD` with libgtk-nocsd and `GTK_CSD=0` inherited |
| G3 | a compiz crash (`kill -SEGV` of compiz, ordinary signal, not crafted input): only systemd's Restart=on-failure brings compiz back; no second compiz started by a watcher (bpftrace on execve, or the journal) |
| G4 | regressions: the panel, launcher and dash work; a GTK3 and a GTK4 application started from a terminal keep NoCSD; the -1013-029 and -1013-030 adw dialog cases (popped-out AdwDialog) still pass with the package's own tests |
| G5 | the package's build-time tests pass, plus a new unit test: a process whose `/proc/self/exe` basename is compiz gets the inert path (if the test harness can fake it; otherwise covered by G1) |

## Questions for the Challenger

1. Is matching the basename of `/proc/self/exe` the right identity? (`unity --replace` runs `compiz --replace`, and
   unity7.service runs `/usr/bin/compiz`.)
2. Is a per-hook early return the right shape, or is there a smaller central switch in this code that keeps every hook
   inert?
3. The variadic hooks: is falling back to the re-implemented path safe?
