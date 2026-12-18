# UNITY-20261214-004 Design Challenger, round 1 (2026-12-18)

Reviewed: DESIGN.md at 5512112, card README, notify-osd 0.9.35+20.04.20191129-3 source.

REVISE

**Reasons** (the affected card fields are the DESIGN Change, Invariant, Tests and Target checks sections)

1. **The layer is right.** notify-osd's `stack_layout()` is the code that drops these notifications. Unity's lock screen never sees a notification. A separate daemon would compete for `org.freedesktop.Notifications`. A quilt patch in notify-osd is the smallest place to restore the invariant. The architecture stands; the mechanism has gaps.

2. **Holding in `stack_layout` happens too late.** `stack_layout` only looks at the head of the queue (`stack_select_next_to_display`). It returns NULL while any bubble is visible. While a critical bubble is on screen, non-urgent arrivals stay in `self->list` as live Bubbles. The card notes the critical bubble is still on screen after unlock, so those queued bubbles then play one after another, plus the summary. That breaks invariant 3. They also count against the `MAX_STACK_SIZE` check in `stack_notify_handler`.

3. **`app_name` cannot be read in `stack_layout`.** The Bubble does not store it; it reaches only `log_bubble`. The urgency (low or normal), append flag, icon-only flag and pixbuf icons (`image_data`) live inside the Bubble. The design must say where each held field comes from.

4. **A replaces-id update for a held id has no sender check.** For a held id, `find_bubble_by_id` returns NULL, so a new bubble keeps the id the client sent. A different sender could then replace or hijack the held entry, or two entries end up with one id.

5. **`CloseNotification` on a held id currently does nothing.** `stack_close_notification_handler` only searches `self->list`, so it returns TRUE and sends no signal.

6. **Release at unlock can still lose entries silently.** The released bubble or summary goes back through `stack_layout`, and `dnd_dont_disturb_user()` also checks fullscreen and idle-inhibit. A browser playing video when the user unlocks would discard the summary (its ids were already closed) or the single entry (no `NotificationClosed` at all). That breaks invariant 2.

7. **The summary bubble's own close signal is broadcast.** It has no sender, so `bubble.c` calls `dbus_send_close_signal(NULL, id, 1)` and the destination is unset.

8. **Close reasons: reason 3 is wrong for anything notify-osd closes on its own.** The spec defines 3 as "closed by a call to CloseNotification", and no client called it for collapsed or summarised ids. Reason 2 would be false as well, and 4 tells the client nothing. Decision: reason 1 for collapsed, aged out, capped, folded into the summary, and discarded by another do-not-disturb reason at release. Reason 3 only when a client calls `CloseNotification` on a held id.

9. **Unlock detection.**
   - Unity's `ScreenSaverDBusManager` emits `ActiveChanged` from its own object even when light-locker owns the name: the signal is emitted whether or not Unity holds the name. notify-osd must subscribe through a proxy bound to the name `org.gnome.ScreenSaver` (dbus-glib's name proxy follows the owner), not with a match on the interface alone.
   - In Unity, `IsActive()` is true when the screen is blanked or locked, so "locked" really means blanked or locked. That is acceptable (nobody is watching the screen), but the function name and the card must say so.
   - Relying on the next `Notify` as the fallback can leave entries held for hours. A cheap poll (GetActive about every 60 s while the held list is non-empty) closes that gap.
   - The synchronous GetActive (2 s timeout) is already called on every layout today, so the hot path costs nothing new. Call it once per layout, not twice (the new lock check plus `dnd_dont_disturb_user`).
   - Edge races are acceptable: the main loop handles calls one at a time. A Notify that lands between unlock and the signal is shown directly, and the summary queues after it.
   - Lock edge: a bubble shown just before the lock times out behind it (reason 1 sent). That is outside the invariant but must be written down as known.

10. **Age limit.** A monotonic clock stops during suspend, so an overnight lock with suspend would never age out. A wall clock jumps on NTP corrections (this project has seen clocks lag after resume). Use `CLOCK_BOOTTIME`. 4 h is acceptable.

11. **Memory and privacy.** "50 small records" holds only if icon pixbufs and bodies are bounded; an `image_data` avatar can be about 256 KB. The summary appears only after unlock, so naming apps is fine. App names must be markup-escaped, because the body is rendered as markup.

12. **Forced quit and crashes.** The `_arm_forced_quit` change is right. Losing held entries on a crash or on logout is acceptable best-effort, but it must be documented. Note that today the 500-id check never fires for a held bubble, because `bubble` is set to NULL.

13. **Translation: take (ii), but only with `ru.po` in the same patch.** Otherwise (ii) behaves exactly like (i) for Russian users. Cost:
    - `AM_GNU_GETTEXT([external])`, `po/` and `SUBDIRS`;
    - `bindtextdomain` in `main.c`;
    - autopoint, which dh-autoreconf already brings in.

    Reject (iii): it mixes apps under one title. Keep the strings plural-safe with `ngettext`, and use "+N" instead of "and N other", which is hard to inflect in Russian.

14. **Tests.** `stack.c`, `dnd.c` and `dbus.c` need a live session bus and an X display, and `dbus_send_close_signal` uses a static connection. As designed, the new tests in `test-stack.c` would need a full xvfb plus dbus environment and would never run in the build.

**Required changes**

- **A.** When locked, move every non-urgent, non-visible, non-synchronous bubble to the held list, at push time and again in `stack_layout`. Never only the head of the queue.
- **B.** Add an app-name field to the Bubble, or make the hold decision in `stack_notify_handler`. List the stored fields: id, sender, app_name, summary, body (length-bounded), icon name, or a pixbuf ref scaled down or dropped, urgency, append flag, arrival time (`CLOCK_BOOTTIME`).
- **C.** In `stack_notify_handler`, before pushing, look up the replaces-id in the held list. Same sender: update in place. Different sender: id 0, as for live bubbles.
- **D.** Collapse by sender + app_name + summary. For append-flag entries, join the bodies (bounded) instead of keeping only the newest.
- **E.** Make `stack_close_notification_handler` remove a held id and send reason 3.
- **F.** Use the reasons in point 8. Send them when the summary is pushed.
- **G.** At release, if another do-not-disturb reason (fullscreen, idle-inhibit) is active, send reason 1 for every held id instead of discarding silently. Also adding reason 1 to the existing discard path, in the same lines, is recommended; it fixes the side finding.
- **H.** Do not broadcast a close signal for the summary bubble.
- **I.** Subscribe to `ActiveChanged` through a proxy for the name `org.gnome.ScreenSaver` (owner-filtered). Add a periodic GetActive check while entries are held. Call GetActive once per layout.
- **J.** Put the held-list logic in a separate module with no GTK or D-Bus, with the clock and the close-signal sender injected. Run its unit test in `override_dh_auto_test`. The xvfb run of `test-modules` stays with the Verifier. Add mutations: swap reason 1 for 3; remove the sender check; hold only the head of the queue.
- **K.** Add target checks:
  - a bubble visible at the moment of lock;
  - a Notify 0–1 s around lock and around unlock;
  - `notify-send --wait` while locked (it must return at unlock);
  - `CloseNotification` on a held id;
  - a replaces-id update from a different sender;
  - a critical bubble still visible at unlock with held entries;
  - fullscreen video or idle-inhibit active at unlock;
  - blank without lock (light-locker late locking, or Unity blanking): `ActiveChanged(false)` on wake;
  - light-locker emits `ActiveChanged` (true and false) through the greeter VT switch, and only the owner's signal is acted on (check with dbus-monitor);
  - a Russian-locale rendering of the summary;
  - an append-hint client;
  - a music player that uses replaces-id.

Fullscreen and idle-inhibit staying "discard" is consistent with the invariant, which covers only the lock, once G is done. The 50 cap and the 4 h age limit are approved.
