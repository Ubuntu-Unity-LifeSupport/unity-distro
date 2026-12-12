# Verifier report: gtk-nocsd 4.8-1+unity7 (source de51f57)

Independent Verifier, 2026-12-12 (~21:40Z). It reviewed logs and code only and reproduced nothing on a VM.

**VERDICT: PASS.** No blocking issues.

## Findings (not blocking)

1. **The G5 check "GTK_CSD not touched" cannot fail.** `test-inert-plugin.c` reads `csd_before` inside
   `test_inert_run()`, after the library constructor has run. The unpatched constructor already sets `GTK_CSD=0`, so
   the values before and after would both be "0" on +unity6. The "LD_PRELOAD unchanged" check has the same problem.
   The README's claim that G5 shows the inert library leaves the environment alone is therefore not shown; the live
   check cannot show it either, because `GTK_CSD=0` is in the user manager's environment. The code does guarantee
   it: the inert constructor returns before any `setenv`, and the only other environment writes are on the crash and
   unload paths, which an inert process does not reach. Suggested: assert `getenv("GTK_CSD") == NULL` in the compiz
   run (run-inert.sh unsets it) and correct the README.
2. **The G1b GTK 3 control step (gedit from the shell) produced no gedit hits** in logs/03 (line 54) and logs/06
   (line 48). The probes are shown to work through other processes (bamfdaemon, nemo-desktop, unity-panel-service),
   which the README cites, but the card did not say the gedit step gave nothing.
3. **The G5 control does not check the titlebar or the SIGSEGV handler**, so those inert checks have no positive
   counterpart in the same setup. G5 still fails on the unpatched library (no "inactive in compiz" line, and
   `g_module_symbol` gives the library's own `gtk_window_present`).

## Checked and met

4. Code against DESIGN round 2 and C1-C6: 44 exported functions without the GTKNoCSD prefix; 41 use
   `GTKNOCSD_PASS`/`_VOID`; `dlsym`, `g_object_new` and `gtk_show_about_dialog` have their own inert paths at the
   top of the body. No inert path reaches GetReferences, Magic, an `o_` pointer, `setenv` or a NULL call; failed
   lookups are cached; Magic has a second guard. The owner-library fallback through `dlopen(RTLD_NOLOAD)` meets C1
   (every `g_` symbol routes to gobject: broader than asked, harmless). Acquire/release atomics; a race only repeats
   a lookup. `o_dlsym` set on first use (C2). `g_object_new` matches GLib's own calls. `gtk_show_about_dialog`
   meets C3 (destroys rather than hides, documented). Other processes pay one cached atomic branch per hook and one
   `readlink`. Exact basename compare; NUL-terminated; a "(deleted)" suffix leaves the library active.
5. The tests run in the build (`execute_after_dh_auto_test`); the loader links only libdl and opens the plugin
   `RTLD_NOW` without `RTLD_GLOBAL`; the binary is copied under both names. The sbuild log shows
   `inert-compiz: PASS` and `inert-not-compiz: PASS`, the 0001/0002 cases pass, "Status: successful".
6. The README results table matches the logs (SigCgt 00000001000144eb vs 0000000100014003; watchers only on +unity6;
   journal line count 1 -> 2 -> 3; uprobes Magic 2 / refs 9747 vs 0 in compiz; cgroups and 5 maps; NRestarts 1;
   calculator screenshot with a server-side title bar). The limitations are stated honestly.
7. Provenance: manifest names de51f57 (tree 70030ee); 9 artifact hashes and the log hash match; `.debian.tar.xz`
   equals `de51f57:debian`; orig hash matches; deb 4f51548d… and the installed library 6cf84430… match;
   4.8-1+unity7 > 4.8-1+unity6; changelog trailer +0000 before the build start; commits by NeiroNext with
   Assisted-by and no Signed-off-by; DEP-3 header like 0001/0002; symbols file unchanged, no dh_makeshlibs warnings.

Notes: the owner lookup keeps a `dlopen` reference when the symbol is not found in that library (negligible).

## Owner's response

Findings 1-3: the README now states them as limitations (the environment claim rests on the code, not on G5; the
control's scope; the gedit step gave no hits, cause not investigated). The test code is unchanged in this build;
strengthening the assertion would mean a new source commit and rebuild, offered to C.
