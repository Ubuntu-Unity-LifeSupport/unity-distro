# UNITY-20261214-004 Design Challenger, patch review round 3 (2026-12-19)

Reviewed: the amendment after Verifier pass 1, in the patch-queue tree before commit:
- `held_expire` is called after the hold in `stack_hold_bubble`, and after `dbus_g_method_return` in
  `stack_notify_held`, as DESIGN §8 asks;
- test-held gains `replace-refreshes-age` and `discard-all-closes-reason-1`.

Also read: dev/smoke-04.txt.

**APPROVE.**

1. **The returned or kept id cannot be expired by the same hold.** Every return path of `held_add` gives the returned
   entry the current time from the clock that `held_expire` reads:
   - replace in place: held.c:286;
   - both collapse branches: :297;
   - a new entry: :325;
   - the cap removes only the head of the list, and the new entry is appended last.
2. **Ordering.** In `stack_notify_held`, expiry runs after the reply. `stack_hold_bubble` can run before a Notify reply
   (stack_layout from the handler). It can close only entries at least 4 h old, whose replies went out long ago. The one
   early close possible for an unanswered id is the existing append-collapse close at stack.c:409. That needs a
   non-urgent bubble past `stack_notify_held` while locked: a theoretical race with the cached lock state. It predates
   this change and is not affected by it.
3. **No list hazard.** `held_expire` saves the next link before each delete. `stack_hold_queued` saves `next` before
   calling `stack_hold_bubble`. The close callback only emits a signal. In `stack_notify_held` the `held` pointer is
   last read inside the `held_add` arguments.
4. **No other change.** Entries and carried tallies older than 4 h now go during the lock instead of at unlock, as §8
   says. After `held_add` the list is never empty, so forced quit and the poll start are unchanged.
5. **The tests check what they claim.** `replace-refreshes-age` fails without held.c:286. `discard-all-closes-reason-1`
   checks the count, both ids, reason 1 and the empty list.

Notes, not blocking:
- **N1.** No test protects the arrival time at held.c:297 on the append-collapse path, which returns the old id.
  *Taken:* the test `append-refreshes-age` was added. With line 297 removed it fails at test-held.c:234; it passes on
  the tree. test-held is 16/16 under G_DEBUG=fatal-warnings.
- **N2.** The placement of the two `stack.c` calls is shown by smoke-04 and target runs, not by a unit test. This is
  acceptable for a 2-line change.
