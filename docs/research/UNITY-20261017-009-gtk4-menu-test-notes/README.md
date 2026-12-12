# unity-gtk4-menu 0.15: tests that pin what cases 24, 27 and 28 claim (UNITY-20261017-009)

```yaml
task: UNITY-20261017-009
title: unity-gtk4-menu tests - 0.14 Verifier notes (test 28 does not exercise proxy_free's compare-then-clear, test 24 has
  two checks that pass without the behaviour, test 27(c) log text shared by two paths)
package: unity-gtk4-menu 0.14 (live) -> 0.15
target_series: resolute
task_kind: package
architectural_task: false
design_challenger_required: false (test-only, plus one log message; a local mechanical change)
```

## Origin

The 0.14 Verifier (UNITY-20261013-028 card, "Verifier (2026-10-17)", findings 1-3) found three cases that pass without
the behaviour they are named for. The code was correct by inspection; no test pinned it.

## What changed (unity-gtk4-menu `b/UNITY-20261017-009`: c105634 tests, bac27f6 release 0.15, on 0.14 e308fc5)

- **Case 24.**
  - Before: it waited for the substring "relook", which the line "relook: the menu followed is kept" also contains.
    Its second wait therefore returned at once. Its "shown=1 primary=0" check was met by the realize look's line.
  - Now:
    - it counts the bare relook lines (`] relook\n`);
    - it checks that the relook printed the Doc menu's candidate line itself (one more than after realize);
    - it checks that showing the followed button again causes **no** relook.
  - The first version of the new check expected a second relook there. That was the old case's expectation, and the
    old wait had always hidden it. It failed in a first dev run, which was not kept (logs/01 is the rerun after the
    correction): `late_mapped` skips the followed owner by design (src/unity-gtk4-menu.c, `widget == rec->owner`);
    0.14, with the same follow code, passes the corrected case (logs/03).
- **Case 27(c).**
  - Before: the window's destroy handler and `rebuild_idle` printed the same "no longer followed" text.
  - Now: `rebuild_idle` logs "the menu's window was gone at a rebuild; the menu is no longer followed". The case checks
    the destroy handler's line and the absence of the rebuild line. Case 17's count of "no longer followed" (`tests/latetest.c`) still
    matches both texts, and stays 1: the destroy handler's `stop_following` removes a pending rebuild (Verifier).
- **Case 28.** It now also checks that the `demo.flag` property action's stand-in mirrors the page shown and not the
  hidden one. The demo box class got a boolean `flag` property with `gtk_widget_class_install_property_action`.
- **New case 36: compare-then-clear.**
  - Case 28's pages have different holders, so an unconditional clear in `proxy_free` passes it.
  - Case 36 puts one demo-box holder above the stack, so both pages' buttons share the holder. The stand-in moves to
    the other owner. The old stand-in is freed after the new one exists, and the holder's
    `gtk_widget_action_set_enabled` must still reach the new stand-in.

The library's code is unchanged apart from the one log message.

## Results (target2, live stack, logs/)

| run | library | result |
|---|---|---|
| logs/01 | dev build of b/UNITY-20261017-009 (make on target2) | 38 of 38 cases PASS (1-35 without 6/10, 1f, 3f, 36, adw6, adw6a) |
| logs/02 | the same with `proxy_free`'s compare removed (a mutant) | 24, 27, 28 PASS; **36 FAIL** ("the old stand-in's end cut the new one off the holder") |
| logs/03 | the installed 0.14 | 24, 27, 28, 36 PASS (0.14 has the compare) |
| logs/04 | dev build under valgrind | 28, 36 PASS |
| logs/05-07 INVALID | — | dpkg was locked by unattended-upgrade; the runs used 0.14; not used |
| logs/05, 06 | **the gated deb** (build-0.15, deb sha256 65e12e94…, installed library 3cd0a321…, `apt-get install ./…deb` rc 0, dpkg -V clean) | **38 of 38 PASS** |
| logs/07 | the gated deb under valgrind (18, 22, 28, 35, 36) | 5 of 5 PASS |

The test program was built on target2 from the committed `tests/latetest.c` (sha256 79d1a04a…, the same on both
sides). Stack: libgtk-4-1 4.22.4+ds-0ubuntu0.2, libgtk-nocsd0 4.8-1+unity6, from the live archive.

## Build

`build-0.15/`: `scripts/build_sbuild.py --task-id UNITY-20261017-009` of bac27f6 in the 2026-12-10 resolute chroot; the
manifest lists every artifact's sha256. The source tarball is not committed (as for other cards).

## Verifier (verifier-bac27f6.md): PASS, REVIEWED

No blocking finding. Corrected in this card: the "no longer followed" count is case 17's, and the first failing dev
run of case 24 was not kept. Only case 36 was mutation-tested; for cases 24, 27(c) and 28's flag check the Verifier
checked by reasoning that each fails without its behaviour. Log headers print the guest boot time in the guest's
local time (EET) beside UTC times.

Clock note: the "at …Z" headers and install times in logs/01-07 are target2's own clock in the boot after the 15:22Z
Clean-2 restore, which ran about 3 minutes behind builder (seen at 16:34Z). No result depends on them.
