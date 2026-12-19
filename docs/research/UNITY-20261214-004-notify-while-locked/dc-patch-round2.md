# UNITY-20261214-004 Design Challenger, patch review round 2 (2026-12-19)

Reviewed: notify-osd b/UNITY-20261214-004 at 6b76c9b (debian/patches/0002), dev/smoke-03.txt.

**APPROVE.** The patch is fit to go to sbuild and target testing.

Line numbers are in `patch-queue/b/UNITY-20261214-004`. That tree matches the `debian/patches/0002` file in `b/UNITY-20261214-004` 6b76c9b line for line; I checked by diffing the added and removed lines.

1. **Finding 1, startup (fixed).** `stack_new` (stack.c:557–586) no longer calls into dnd. It only does `held_new`, which is plain GLib, and connects the `value-changed` signal. `stack_watch_screen_lock` (stack.c:591) is called at main.c:97, after `dbus_create_service_instance` (main.c:73) and `register_g_object`. Nothing else at startup reaches `dbus_get_connection` or dnd:
   - `defaults.c` and `observer.c` contain no dbus or dnd calls;
   - `held_new` makes no D-Bus call;
   - the only `dbus_get_connection` callers are dnd.c and dbus.c, and nothing reaches them before main's registration.

   smoke-03 agrees: `NameHasOwner` is true and the daemon stays alive in all 8 cases. The `startup-locked` case gets id 1 held right after start, so GetActive works on the shared connection.

2. **Finding 2, one lock read (fixed).** `locked` is computed once (stack.c:897–900). The release depends on that local (902–903). The held lookup and sender check now run after the release (905–910), so no stale pointer survives. The old `held && held_find` re-check is gone correctly. `g_warn_if_fail (new_id != 0)` sits on both new-id paths in `held_add` (held.c:309, 317). On the update path `new_id=0` is legitimate and never reaches either warning.

3. **Finding 3, GetActive per Notify (fixed).** For urgency ≥ 2 or synchronous notifications, `!held_is_empty(...) && dnd_is_screen_locked()` (stack.c:900) makes no ScreenSaver call when nothing is held. 912–913 then force `locked = FALSE`. stack_layout's check (display.c:300) is skipped for urgent bubbles and is never reached for synchronous ones.

4. **Finding 4, lost id in the collapse (fixed).** stack.c:381–393 sends `dbus_send_close_signal(sender, id, 1)` when `held_add` returns another id. The only such return is the append-collapse in held.c:301–306. The replace-collapse returns `new_id`, and the in-place update cannot happen here because `replaces_id` is 0.
   - Minor, record only: this close is immediate, not deferred. It can only come before the Notify reply if a new non-held bubble is pushed and the lock flips inside the same handler call, which is rare. `stack_close_later` would make it uniform, but this does not block.

5. **Finding 5, close before the reply (fixed).** display.c:318 now uses `stack_close_later` (stack.c:322–336).
   - It copies the sender before the bubble is unreffed (display.c:318 runs before 324).
   - The callback frees both allocations and returns FALSE.
   - A NULL sender (the summary) is dropped early, consistent with the NULL-dest guard.
   - It cannot race the reply. The handler sends its reply with `dbus_g_method_return` (stack.c:1224) before going back to the main loop, and nothing in the handler runs the GLib main loop: dbus-glib's blocking proxy calls block on the pending call without dispatching idles. The outgoing queue is FIFO, so the reply always goes out before the signal.
   - The cost: if notify-osd exits while an idle is still pending, one small struct leaks. That is harmless.
   - Not exercised by smoke-03, because there is no fullscreen window under Xvfb. It stays on the target list with an async client.

6. **Finding 7, avatar aspect (fixed).** stack.c:938–950 scales the longer side to 64 and the other proportionally, with a floor of 1. The integer maths is sound. 64 instead of 48 is fine, because `bubble_set_icon_from_pixbuf` rescales anyway. Findings 6 and 8 are left as recorded, which is acceptable.

7. **Smoke-03 supports the behaviour:**
   - **startup-unlocked:** shown, then reason 1 after about 10 s.
   - **lock-three-two-apps:** at unlock all 3 ids get reason 1 together and one summary is shown.
   - **lock-single:** stays silent while locked. It is shown at unlock under its own id, and closes about 10 s later.
   - **critical:** shown, not held.
   - **close-held:** reason 3 straight away.

   The build of `src/` has 0 warnings in the touched files.

8. **The relock case is consistent with the design's known limit.**
   - The summary became visible at 0.84 s, immediately after the first unlock. So at the 1.23 s re-lock it was already on screen, and the limit in DESIGN.md:38 applies: "a bubble already on screen when the lock starts times out behind the lock".
   - Fold-back is specified only for a summary that is still queued at re-lock (DESIGN.md:119–121).
   - C/c1 getting id 4 is correct, because the summary bubble used id 3.
   - The case name `relock-summary-pending` is misleading: the pending fold-back path (`stack_fold_summary`, display.c:302) was never exercised. Covering it needs a critical bubble holding the display at unlock, so it belongs in target testing.

9. **The sync case's id 0 and close for id 0 are stock behaviour.** In stock (`/srv/build/B-1214-004/src/src/stack.c:690`), `real_id = bubble_get_id(bubble)` keeps the client's 0. Synchronous bubbles never go through `stack_push_bubble`, which is what allocates ids. `stack_display_sync_bubble` (stock display.c:197–235) connects `timed-out` to `close_handler`, and the bubble's close path sends `NotificationClosed` with the bubble's id (bubble.c:2868 and 3014), which is 0. The patched tree has the same lines (stack.c:1095, 1197–1199). The patch does not cause this.

**Still for target testing:** the fullscreen discard with an async client (finding 5), a re-lock while the summary is still queued, and the round-1 timing cases around lock and unlock.
