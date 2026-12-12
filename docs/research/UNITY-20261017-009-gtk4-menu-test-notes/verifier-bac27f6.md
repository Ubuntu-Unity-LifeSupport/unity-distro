# Verifier: unity-gtk4-menu 0.15, UNITY-20261017-009 (2026-12-12)

An independent read-only subagent. It reproduced nothing on a machine.

VERDICT: PASS
REVIEWED. I reproduced nothing on a machine. I only unpacked the .deb into the scratchpad to hash its library.

**Findings.** None of them blocks the release.

1. **Card cites the wrong case for the "no longer followed" count** (card, section "Case 27(c)"). The card says "Case 18's count of 'no longer followed' still matches both texts". That count is in case 17 (`tests/latetest.c`:1060-1062), not case 18. The count is still valid: the destroy handler (`src/unity-gtk4-menu.c`:1334-1337) logs once, and its `stop_following` → `release_source` removes any pending `rebuild_idle` (:1285-1287), so the new rebuild text cannot also appear. A bug that ran both paths would make the count 2 and fail.

2. **A card claim the logs do not support.** The card says case 24's first new version "failed (logs/01, first run)". logs/01 holds only the final 38/38 run, and no log shows that failing run. The code supports the conclusion anyway: `late_mapped` returns early for `widget == rec->owner` (:2001). logs/03 adds indirect support: 0.14, which has the same follow code, passes the new case 24.

3. **Only case 36 was mutation-tested.** For cases 24, 27(c) and 28's flag check, "fails without the behaviour" rests on reasoning, which I checked:
   - **Case 24** (:1270-1292):
     - `"] relook\n"` matches only the bare `note("relook")` line (:1674). The note format `[unity-gtk4-menu PID] ` (:67) makes it unique, so the "kept" line no longer counts.
     - `docs + 1` requires the relook's own `find_menu_model` to print the Doc candidate line. A relook that never looks again fails it.
     - The second half, "no relook when the followed button is shown again", correctly describes the code and does not pin a bug. The menu was kept, so `rec->owner` is still `b_main`. Its map is skipped by design, and its unmap/destroy handlers are the only owner triggers (:1352-1355). Had the menu switched to Doc, `b_main` would no longer be the owner and would trigger a relook. Its `== 1` locks in that skip; a future change that relooks here will have to update the case.
   - **Case 27(c)** is meaningful now. The destroy handler's text is unique to it (:1336 versus :1599). Without that handler, `relook_idle` stops silently (:1660-1662), so `CHECK_LOG(1, ...)` at :1365 would fail.
   - **Case 28's flag check does tell the shown page from the hidden one.**
     - `proxy_for` connects `property_notified` with `g_signal_connect_object(holder, ...)` (:976-979). After the move, `holder` is `box[1]`.
     - A stand-in that was not moved would stay bound to `box[0]`. It would fail the first check, and the second check too.
     - A stand-in that copied its state once and never followed it would fail the second check.
     - Only `demo.act`'s old action gets the extra reference, not `demo.flag`'s. So the case does not test whether an outliving old flag stand-in's live notify binding could leak. By the code it cannot, because it sets state on the old action object, which is no longer in the map.
   - **Case 36** pins compare-then-clear correctly. The test keeps the old action alive, so `proxy_free` runs only at the `g_object_unref(old)`, after the new stand-in has set the holder's `PROXY_KEY`. The mutant's unconditional clear then cuts off the forwarding in the `gtk_widget_action_set_enabled` shim (:2445-2449). logs/02 shows exactly that failure, and logs/03 (0.14) passes.

**Notes**
- **Flakiness.** The new waits are either negative checks or synchronous: notify and `proxy_free` on unref run synchronously. Case 24's `spin(500)` can only miss a late relook (a false pass), never cause a false failure. `wait_log_n` keeps its 3 s ceiling, and cases 28/36 passed under valgrind (logs/04, 07). No existing assertion was weakened: `CHECK_LOG` is presence-only, and the old "kept" check became an exact count.
- **Old log text.** The only other occurrences of "the menu's window is gone; the menu is no longer followed" are the historical 0.14 log `docs/research/UNITY-20261013-028-follow-shown-menu/logs/18-epiphany-sigterm-0.14.txt`. Nothing in the tests (latetest.c, latetest-adw.py, gjstest.js, classtest.c), the meta repo's scripts or docs parses it, and that log came from the destroy-handler path, whose text is unchanged. Both strings are in the built library.
- **Provenance.** All checks pass:
  - The manifest's `source_commit` is bac27f6, and its `source_tree_hash` 223d3cd… equals `bac27f6^{tree}`.
  - All 6 artifact sha256s match the files in build-0.15, including the deb 65e12e94….
  - `dpkg --compare-versions 0.15 gt 0.14` is true.
  - The changelog trailer is `+0000` with the same maintainer string as 0.12–0.14.
  - Both commits are by NeiroNext <mihail.rozshko@gmail.com>, carry `Assisted-by:`, and have no Signed-off-by.
  - The .deb is untracked because `.gitignore` excludes `*.deb`. The `.tar.xz` is untracked, as the card says.
- **Gated-deb logs.**
  - The library in the .deb hashes to 3cd0a321…, the same as log 05's installed hash and the headers of logs 06 and 07.
  - The `latetest.c` sha 79d1a04a… in log 06 equals the committed file.
  - The results are 38/38 and valgrind 5/5.
  - The three INVALID logs show library 4aab1227… (0.14) or dpkg rc=2. They are named INVALID and the card marks them "not used". No result claim relies on them.
- **Minor.** Log 05's `boot 17:21:06` has no time zone while the install time is in Z, so it reads ambiguously.

Files: `/home/claude/work/b/unity-distro-1017-009/packages/unity-gtk4-menu/tests/latetest.c`, `/home/claude/work/b/unity-distro-1017-009/packages/unity-gtk4-menu/src/unity-gtk4-menu.c`, `/home/claude/work/b/unity-distro-1017-009/docs/research/UNITY-20261017-009-gtk4-menu-test-notes/README.md`.
