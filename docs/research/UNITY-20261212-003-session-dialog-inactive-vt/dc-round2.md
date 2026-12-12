# Design Challenger, round 2 (2026-12-12)

The same ephemeral subagent, read-only, on DESIGN.md "Revision 2".

VERDICT: APPROVE

- The three round-1 blocking points are resolved:
  - gating, kicks and backoff;
  - only the missing grab is asked for;
  - the focus step runs on a newly obtained keyboard grab.
- The ungated first try in Show is correct. The foreground X calls are unchanged; a first try that succeeds while
  locked is today's behaviour; gating it could only lose dialogs to a stale LockedHint.
- Re-arming the one-shot timer from inside its own callback is safe:
  - GLibSource.cpp:37-38 and 41-53: ~Source clears callback_data_->self;
  - GLib holds the callback data across dispatch;
  - DestroyCallback (113-129) then skips the emit.
  The condition is that the lambda must not touch the old Source after the reset.

Non-blocking (adopted):
- The repeated request does one ungated try, without arming a timer while blocked, for the same stale-LockedHint
  reason as the first Show.
- The tick checks InputBlocked() before any grab call.
- The wakeup measurement window while locked covers at least 2 s after the lock.
- An optional unit test of the gate.
