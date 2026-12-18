# UNITY-20261214-004 Design Challenger, round 3 (2026-12-18)

Reviewed: DESIGN.md revision 3 at dfb9fd8, dc-round1.md, dc-round2.md, notify-osd source.

**APPROVE**

I checked revision 3 against the notify-osd source in `/srv/build/B-1214-004/src/src`. Round-2 points 1-5 are resolved, and points 6-9 are recorded in the new "Conditions from DC round 2" section. I found no defect that needs a revision 4. The gaps below are small and can be closed during implementation, so they are attached as binding conditions.

**Points 1-5**

1. **R2.1 (hold point): resolved.** The hold decision now sits after the dialog check (stack.c:613) and before the live lookup at :633, `bubble_new`, and the append merge at :676. The held path builds no Bubble and calls `dbus_g_method_return` with an early return. That skips the bubble dereference at :828. A replaces-id that hits a live bubble keeps today's in-place update. That is safe: the `stack_push_bubble` update branch (:394) and then the `stack_layout` safety net keep it off the lock screen. The `MAX_STACK_SIZE` behaviour (:596) and the separate cap of 50 are written down.
2. **R2.2 (ids): resolved.**
   - `stack_alloc_id()` skips ids in both the live and the held list.
   - Held entries always get fresh ids, so they never keep an unknown client id.
   - The held list is searched on every Notify.
   - Together these close every route by which a live bubble could take a held id, including the client-chosen-id case at :655. A released single entry therefore always reaches the append branch of `stack_push_bubble`.
3. **R2.3 (app_name): resolved.** Bubble gets an app_name field and getter, and icon-only is now a stored field. `bubble.h` has neither today, so both are needed. "Visible" means `bubble_is_visible()`, and the delete-link plus unref pattern matches today's discard (display.c:305-309). The weak ref only removes the bubble from the list (stack.c:247), and unref sends no close signal. So moving a bubble does not close its id.
4. **R2.4 (NULL sender): resolved.** The guard goes in `dbus_send_close_signal` (dbus.c:103), which today passes `dest` straight to `dbus_message_set_destination`. That covers bubble.c:2868 and :3014 and stack.c:852. The callers in dialog.c (:68, :97) always pass a sender, so they are unaffected.
5. **R2.5 (re-lock): resolved.** The design chose to fold the summary's tallies back and drop the summary itself. Its ids were already closed, and with the NULL guard, dropping it sends nothing.

**Conditions (implementation and Verifier)**

6. **Carried tallies at release (new gap).** The design does not say how `held_take` treats tallies folded back from a dropped summary. If the next release has one entry, or none, it would show that entry alone or nothing, and the folded count would be lost from the user's view. Required:
   - The release counts carried tallies plus entries. Any carried tally means a summary is shown, also with 0 or 1 entries.
   - At a discard for another do-not-disturb reason, the carried tallies are cleared.
   - The age limit applies to the carried tallies too, or the design says it does not.
   - test-held covers this case.
7. **Summary exemption on the safety-net path too.** The `stack_layout` safety net must also treat a summary at the head of the queue with fold-back, and must not hold it. This covers a re-lock whose `ActiveChanged(true)` was missed.
8. **Live bubble from another sender, while locked.** If a hold-eligible Notify's replaces-id hits a live bubble owned by another sender, it becomes a new held entry with a fresh id (today's `id = 0` at :641). It must not go to the live path.
9. **Forced-quit threshold (new gap).** The early return skips `bubble_get_id (bubble) == FORCED_SHUTDOWN_THRESHOLD` (:828). If id 500 is allocated to a held entry, notify-osd's memory-leak workaround is never armed, because ids only grow. The held path, or the release, must arm it for that id. Alternatively, the check changes to a one-shot `>=`. `_arm_forced_quit` already waits for an empty held list (Change 7).
10. **Wording in DESIGN.md Change 8.** It says "At most 50 held entries (`MAX_STACK_SIZE`)", which suggests the live constant is reused. That constant is 50 (stack.h:49), but the held cap should be its own named constant, as Change 2 says.
11. **Mutations.** Add these to the Verifier's list:
    - drop the NULL-dest guard;
    - let held entries keep the client's unknown id;
    - re-hold the summary.
