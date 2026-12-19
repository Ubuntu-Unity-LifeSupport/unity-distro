# UNITY-20261214-004 Design Challenger, patch review round 1 (2026-12-19)

Reviewed: notify-osd b/UNITY-20261214-004 at d7b8136 (debian/patches/0002), build-unity1.

**REVISE**

The patch follows the approved design closely. Most of the logic held up under review: the held path, the id allocator, release and fold-back, the NULL-dest guard, held.c, gettext and debian/*. But finding 1 stops notify-osd from starting, so the package is not ready for target testing. Line numbers below are in the patch-queue tree `patch-queue/b/UNITY-20261214-004`.

**Must fix**

1. **notify-osd quits at startup (blocker).**
   - What happens: `stack_new` calls `dnd_watch_screen_lock` (stack.c:543). That calls `get_screensaver_proxy` (dnd.c:235), then `dbus_get_connection()` (dbus.c:41). Because `connection` is still NULL there, that runs `dbus_create_service_instance(DBUS_NAME)`. So `RequestName` for org.freedesktop.Notifications now happens inside `stack_new`.
   - main.c:73 then calls `dbus_create_service_instance` itself. The same shared connection asks for the name again, and the bus replies `DBUS_REQUEST_NAME_REPLY_ALREADY_OWNER`. That is not `PRIMARY_OWNER`, so the function warns "Another instance has already registered", returns NULL, and main calls `stack_del` and returns 0.
   - Before this patch nothing in dnd.c ran until the first layout, which was after main had registered.
   - test-held cannot catch this, and test-modules is not run in the build.
   - Fix: connect the ActiveChanged watch only after main.c:73 succeeds. For example, add a `stack_watch_screen_lock(stack)` that main calls after `dbus_create_service_instance`, or connect it lazily on first use. Don't change `dbus_get_connection`'s side effect.
   - Verifier check: start the built notify-osd under `dbus-run-session`. It must own the name, and a `notify-send` must be answered.

2. **The lock state is read twice in `stack_notify_held`, with the release in between (stack.c:855–898).**
   - Problem: line 862 reads the lock state. If it reads unlocked, `stack_release_held` runs, which may free or release the entry `held` points to. Line 865 then reads the state again.
   - The release makes synchronous D-Bus calls (`dnd_dont_disturb_user_unlocked`) and runs `stack_layout`. That can take longer than the 100 ms cache, so the second read can be a fresh GetActive. If the screen locks in that gap, `held_add(replaces=*id, new_id=0)` runs with a stale `held`. The id is no longer held, so the code falls through to the collapse or new-entry branch with id 0. A held entry with id 0 is created and 0 is returned to the client.
   - Fix: read `dnd_is_screen_locked()` once into a local and use it for both the release decision and `locked`. After any release, look the entry up again (`held = held_find(self->held, *id)`, with the sender check). Also assert in `held_add` that `new_id != 0` whenever a new entry is created.

**Should fix (small)**

3. **One GetActive call per Notify, including volume and brightness OSDs.**
   - Line 862 calls `dnd_is_screen_locked()` on every Notify, even when nothing is held. Before the patch, synchronous bubbles made no ScreenSaver call at all. With the 2 s timeout, a hung locker can now stall volume OSDs.
   - Fix: guard it with `!held_is_empty(self->held) &&`. `locked` already short-circuits on urgency and synchronous, but the line-862 call does not.

4. **An id can disappear without a close signal in `stack_hold_bubble` (stack.c:363).**
   - Problem: the bubble's id is passed as `new_id`. If `held_add` collapses it with the append flag into an existing entry (held.c:301–306), that entry keeps its own id. The bubble's id, which the client already has, is then dropped with no NotificationClosed. That breaks invariant 2. It is rare: it needs a live queued bubble with the same sender, app and title as a held append entry.
   - Fix: `if (held_add(...) != id) dbus_send_close_signal(sender, id, 1);`.

5. **The discard path sends NotificationClosed before the Notify reply (display.c:318).**
   - The discard runs inside `stack_layout`, which the Notify handler calls before `dbus_g_method_return(real_id)`. So the close signal for an id goes out before the reply that gives the client that id.
   - libnotify's synchronous call copes, because the signal is dispatched later. Async clients may drop the signal as unknown. That matters for the target case "fullscreen DND without lock: reason 1".
   - The Verifier should check this with an async client; one possible fix is to defer this one close signal with `g_idle_add`.

**Minor / record**

6. **Bodies moved from a live bubble are filtered twice.** `stack_hold_bubble` stores `bubble_get_message_body`, which is already filtered and unescaped. The release then calls `bubble_set_message_body` again (stack.c:~448), which filters it a second time. Text like `&lt;b&gt;` becomes `<b>` and is then stripped. This affects only bubbles that were queued at lock time or caught by the safety net. Acceptable if recorded.

7. **Avatars are stretched.** `gdk_pixbuf_scale_simple(...,48,48)` ignores the aspect ratio of non-square `image_data` avatars. `bubble_set_icon_from_pixbuf` rescales anyway, so a size cap that keeps the aspect ratio would be better.

8. **dnd.h include guard (`__DND_H` / `__DNS_H`).** It is still broken, but harmless: each translation unit (dnd.c, stack.c, test-dnd.c) includes dnd.h once, and display.c is #included into stack.c without including dnd.h again. Under the minimal-diff rule, leave it.

**Checked and correct**

- **Hold point:** after the dialog check and before the live lookup, `bubble_new` and the append merge. One `dbus_g_method_return` on the held path, none on the FALSE path. `sender` is freed on both paths.
- **Replaces-id:** a held id from the same sender is updated in place; from another sender it becomes 0. A live bubble from the same sender stays live. A live bubble from another sender becomes a new held entry with a fresh id. The held lookup runs on every Notify, and `held_forget` runs when a held id goes live.
- **Id allocator:** `stack_alloc_id` skips both live and held ids. The forced-quit arming is a one-shot `>=`, and the old `==` check is gone. `_arm_forced_quit` waits for both lists, carried tallies included. A released single entry cannot collide with a live id, so it always takes the append branch of `stack_push_bubble`.
- **Moving bubbles into the held list:**
  - `stack_hold_queued` and the safety net move only non-visible bubbles, which hold no slot.
  - Synchronous bubbles are never in the list.
  - The summary is always folded back, never held.
  - Delete-link plus unref is safe with `_weak_notify_cb`.
  - The `stack_layout` recursion is bounded by the list length.
- **Release:** a single entry keeps its id and sender. Pixbuf ownership is correct: the bubble takes the extra ref and the entry frees its own. The summary has no sender and its tallies are attached with `held_tallies_free`. The other-DND path sends reason 1 and clears carried tallies. The poll is removed. Calling the release from inside `stack_notify_held` is safe for the same-sender update.
- **dnd.c:** `ActiveChanged` updates the cache. dbus-glib has a built-in single-boolean marshaller.
- **held.c:**
  - The UTF-8 cap is correct.
  - Collapse closes the older id with reason 1; an append keeps the id. The cap is `MAX_HELD`.
  - Expiry also ages carried tallies.
  - `held_take_single` returns an entry only when there are no carried tallies.
  - App names are markup-escaped, ordered by count then recency, with "+M" for the remaining notifications.
- **Timing and test:** `CLOCK_BOOTTIME`, the 60 s poll, and reason 3 on `CloseNotification` are all in place. test-held covers the design's list, including carried tallies.
- **Gettext:** configure.in, po/Makevars, `-DLOCALEDIR`, the `bindtextdomain` / codeset / `textdomain` calls, and the 3-form ru.po. The build log has test-held PASS and the .mo in the deb.
- **debian/:** the rules have the `nocheck` guard and run only `TESTS=test-held`. Build-Depends add autopoint and gettext. The changelog does not overclaim and has no LP closer. The bubble-window.c and `g_return_val` changes come from the existing 0001 patch, not 0002.

Re-review scope after the fix: findings 1 and 2, plus whichever of 3–5 are taken. Finding 1 should also get a startup smoke check before target testing.
