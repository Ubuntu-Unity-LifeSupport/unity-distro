# UNITY-20261214-004 Design Challenger, round 2 (2026-12-18)

Reviewed: DESIGN.md revision 2 at 4e71397, dc-round1.md, card README, notify-osd source.

REVISE

The revision closes most of A–K, and the layer and overall shape stand. Four mechanism gaps remain in `stack.c`, and they would cause defects if the design were coded as written: points 1–4 below. Each fix is small. Affected sections: Change 2, 4, 5 and 8, and Tests. A, C and H are not fully resolved.

1. **The hold point comes too late (A, B, C).** The design holds "once the hints are parsed and before `stack_push_bubble`". By then `stack_notify_handler` (stack.c:633–720) has already done three things:
   - It looked up the replaces-id among the live bubbles. A held notification could then turn out to be a visible or queued live bubble.
   - It created a Bubble (`bubble_new` plus a weak ref).
   - It ran the append merge: `find_bubble_for_append` searches `self->list` and calls `bubble_append_message_body` on a live `app_bubble`, possibly a visible one hidden behind the lock, before the urgency is even parsed (urgency is set at :729).

   Required: take the hold decision from the raw arguments and hints, right after the dialog check (:613) and before line :633. Build no Bubble on the held path. Append-joins only ever match held entries. Also state what a replaces-id that hits a live bubble while locked does: keep today's in-place live update.
   - The `MAX_STACK_SIZE` check (:596) counts only `self->list`, so it does not block held notifications. Fine with the separate cap of 50; write that down.
   - The held path must call `dbus_g_method_return` and return early. The `FORCED_SHUTDOWN_THRESHOLD` check (:828) dereferences `bubble`.

2. **Id allocation and collisions are not specified.** `held_add` "returns the id", but ids come from `self->next_id` in `stack_push_bubble`, which skips only ids in `self->list` (:410–414).
   - Danger: if a live bubble takes a held id, releasing that single entry with its id hits the "update" branch of `stack_push_bubble` (:394). The released Bubble is never appended or shown and leaks, and the id has no close.
   - Required: one allocator in `stack.c` that skips both live and held ids, used by `stack_push_bubble` and by the held path.
   - The held lookup must run on every Notify, not only on hold-eligible ones. A critical or synchronous Notify, or an unlocked one in the up-to-60 s window before a missed unlock is caught, with a replaces-id equal to a held id:
     - same sender: remove the held entry silently and go live with that id;
     - other sender: id 0.
   - Today an unknown non-zero replaces-id keeps the client's value (:655). Say whether held entries keep that or always allocate fresh ids. Either works if the allocator checks both lists.

3. **No app_name for bubbles moved at `ActiveChanged(true)` or by the `stack_layout` safety net.** The design chose "decide in the handler" for DC B. But A also moves existing Bubbles into the held list, and a Bubble has no app_name (it reaches only `log_bubble`). The summary's names would then be empty or wrong. Required: add an app_name field to Bubble, set in the handler.
   - Also add icon-only to the stored fields (`bubble_set_icon_only`, :764). Without it, a released single entry renders differently.
   - The other getters exist: `bubble_get_icon_pixbuf`, `get_urgency`, `is_append_allowed`, `get_message_body`.
   - Moving queued bubbles is safe. Non-visible queued bubbles hold no slot (slots are allocated only in `stack_layout`), and delete-link plus unref is the same pattern as today's discard (display.c:306). "Visible" should mean `bubble_is_visible()`, which matches what `stack_select_next_to_display` uses.

4. **H covers only bubble.c.** The summary bubble has no sender. Any client calling `CloseNotification(summary_id)` reaches `stack_close_notification_handler` (:852), which broadcasts reason 3. Required: put the guard in `dbus_send_close_signal` (`dest == NULL` → return). That covers bubble.c:2868 and :3014, stack.c:852 and the release paths together.

5. **Re-lock before the summary is shown is not specified.** The summary or the released entry can still be queued behind a critical bubble when the user locks again. A would then move a sender-less summary, whose ids are already closed, into the held list. Required: exclude the summary from re-holding (fold its count back in, or drop it), and say which.

6. **Points that are correct as revised (record as Verifier conditions):**
   - **Name proxy (I):** `dnd.c` already uses `dbus_g_proxy_new_for_name` for `org.gnome.ScreenSaver` (`gscrsvr`). Reuse it with `add_signal`/`connect_signal`. The bus delivers signals for a well-known-name match only from the current primary owner, so a queued Unity's emission is filtered out.
   - **Unity:** `UpdateActive` emits `ActiveChanged` only after its state changes, so a GetActive right after `false` agrees with the signal.
   - **GetActive plumbing:** split `dnd_dont_disturb_user` into a reason result. The handler's hold check adds one synchronous call per non-urgent Notify; reuse it in that Notify's layout rather than calling twice. Any GetActive=false seen while entries are held should trigger the release, not just the 60 s poll.
   - **Close reasons:** match DC 8. Condition: an append to a held entry keeps that entry's id and closes nothing, as the live append path does today.
   - **Bounds:** cap the body at 1024 bytes on a UTF-8 boundary, and also cap summary and app_name. Markup-escaping app names is right even though rendering is `pango_layout_set_text`: `filter_text` strips tags, then unescapes entities.
   - **Age limit and cap:** 4 h on `CLOCK_BOOTTIME` and 50 entries are fine. held.c must keep the pixbuf as an opaque pointer plus a free function, so test-held links GLib only.

7. **Tests (J):**
   - `test-modules` is in `noinst_PROGRAMS`, so it already builds in `make all`. Add `test-held` to `check_PROGRAMS`/`TESTS`.
   - In `debian/rules`, run only `$(MAKE) -C tests check TESTS=test-held`, inside a `nocheck` guard. A bare `make check` would run `test-modules`, which needs X and D-Bus.
   - The autopkgtest (`debian/tests/upstream`) runs the full `make check` and will run test-held too. That is harmless.
   - test-held runs in the C locale, so "plural forms" there means English only.

8. **Gettext (13):**
   - configure.in has no `IT_PROG_INTLTOOL` (intltool is an unused Build-Depends), so there is no conflict with `AM_GNU_GETTEXT([external])`.
   - Correction: `debian/rules` overrides `dh_autoreconf` to run `./autogen.sh`, i.e. `gnome-autogen.sh`, not plain autoreconf. Whether it runs autopoint is unverified here (gnome-common is not installed on builder); the Verifier must confirm autopoint ran and `po/Makefile` was generated in the build log.
   - The patch also needs `po/Makevars`, `po/Makefile.in` in `AC_OUTPUT`, and `-DLOCALEDIR` with `GETTEXT_PACKAGE`.
   - gettext is already pulled in through intltool, and autopoint through dh-autoreconf.
   - `gtk_init` already calls `setlocale`. Add `bind_textdomain_codeset(..., "UTF-8")`.
   - `ru.po` must carry the 3-form Plural-Forms header (`nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);`), with `%d` in every form, and pass `msgfmt -c`.
   - `notify-osd.install` lists only the desktop file, and this is a single-package build, so the `.mo` installs on its own. Verify it is in the .deb.

9. **Target list:** everything is feasible. Telling which locker's signal notify-osd acted on needs notify-osd's own log or debug output next to dbus-monitor; say so in the plan.

**Re-review scope:** only points 1–5 need a revision 3. Points 6–8 can go in as conditions.
