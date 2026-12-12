# UNITY-20261210-001 (private, rule S) - working notes

2026-12-12 ~16:55Z, from code (xorg-server 2:21.1.22-1ubuntu1.3+unity2, Xext/sync.c), not traced:

- Session clients of IDLETIME: unity-settings-daemon's gsd-idle-monitor (X client). cinnamon-session's presence
  (GnomeIdleMonitor of libcinnamon-desktop) goes over D-Bus to the Mutter IdleMonitor interface that u-s-d serves,
  so it has no X alarm of its own. gsd-idle-monitor init_xsync() creates a permanent user_active_alarm
  (NegativeTransition, value 1, events off) for the life of the daemon; idle watches are PositiveTransition at T.
- With that permanent alarm, after every input reset (counter value 0) SyncComputeBracketValues gives greater = 1
  (the NegativeTransition alarm, value < 1), less = none. IdleTimeBlockHandler, greater path: if idle is already >= 1
  when the block handler runs, `idle < *greater` is false; it then only checks the trigger list with the pushed
  value; no trigger is true (NegativeTransition needs < 1, PositiveTransition needs >= T) -> no AdjustWaitForDelay,
  no timer. The wakeup handler that would see idle >= greater and recompute brackets (greater = T) runs only at the
  next wakeup from something else. Until then the idle watch at T has no timer.
- Probe of -006 has exactly this alarm pair (NegativeTransition 1 + PositiveTransition 300) -> fits 14/360 late, 0/360
  with 20 ms delay (with a delay the bracket recompute happens at the 1 ms timer path first? to check), and the
  non-zero counter round.
- Effect: after the last input of a user, the idle watches (blank 15 s, presence idle-delay -> screensaver -> lock,
  dim, sleep) are armed only at the next X wakeup. If nothing wakes X for the whole timeout, the watch fires at the
  next wakeup (e.g. the user's next input). Measured earlier on target: wakeups within 0.5 s after 20/20 inputs,
  idle desktop gaps up to 60 s.
- To measure (passive): uprobe on Xorg IdleTimeBlockHandler/IdleTimeWakeupHandler on target: how often the
  no-timer state occurs after input and how long until the next wakeup; whether the session's watches get armed.

## 2026-12-12 17:00-17:06Z: upstream and first measurements

Upstream (subagent, read-only): not fixed. IdleTime* functions byte-identical in 21.1.22, xserver main (2026-12-11),
server-21.1-branch (2026-12-08), xwayland-24.1/26.1; last logic change f36f5a65f (2013-10-30) and 06b87aa52 (fdo 70476).
XLibre master: only NULL checks. Debian unstable 2:21.1.26-1, Ubuntu 26.10 2:21.1.25-1ubuntu3: no sync.c patch.
No GitLab issue/MR or Launchpad bug for this race (closest: fdo #390 "Multiple xsync timers fail to fire", open 2010;
LP 786901 old fixed bracket bug). Gaps: GitLab comments unreadable without login, Fedora/Arch not checked.

Tracing (target-desktop, Xorg :0 pid 1184, xserver-xorg-core +unity2, Build ID 09721c2b; bpftrace uprobes by address
from our dbgsym; unarmed.bt: IdleTimeBlockHandler returned without AdjustWaitForDelay while the counter has a greater
bracket, window closed by the next IdleTimeWakeupHandler of that counter). Session unlocked, active on vt7.
- run1: one shift press through uinput, then quiet, idle-delay 300: IdleHint at +300.0 s after the input, LockedHint
  1.0 s later; 18134 block-handler calls in 400 s, unarmed 0.
- run2: 30 inputs (shift / 1 px mouse alternating) every 7 s: 18201 calls, unarmed 0, 137 alarm fires.
- run3 (positive control): the -006 probe (alarm created right after XResetScreenSaver, 120 rounds) against the same X:
  unarmed 157, all windows closed within 0-1 ms (hist), 120/120 alarms on time.
Reading: the state exists in this server, the detector sees it; the session's own watch pattern (u-s-d alarms created
once, re-armed by brackets) did not produce it after real input on target; when produced, the busy session X closed it
within 1 ms. Not covered: real hardware, the greeter's X (:1) and unity-greeter's watch, DPMS/blank path, watches
added right after activity by D-Bus clients (presence re-adding an idle watch after becoming active).
- run4 (return from idle, idle-delay 30 s for the run, back to 300 after): 10 cycles of wait for IdleHint+lock,
  loginctl unlock + chvt 7, one shift press. Odd cycles (5): session active 0.01-0.06 s after the input, IdleHint again
  +30.12..+30.18 s after it, lock +0.4..0.75 s later: on time. Even cycles (5): the unlock did not take (LockedHint stayed
  yes, session not active after the input) - harness artefact of unlocking right after the lock, not an idle result.
  281839 block-handler calls in 235 s, unarmed 0; 60 alarm fires.
