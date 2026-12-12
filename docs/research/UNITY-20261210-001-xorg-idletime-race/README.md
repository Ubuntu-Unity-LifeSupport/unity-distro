# UNITY-20261210-001: xorg-server IDLETIME counter race (late idle alarm)

Agent A, target `target-desktop`, 2026-12-12. Outcome: **DEFERRED**. The race is in the X server's code and a client
can provoke it, but with the session's own idle watches it was not seen on target, and idle and lock came on time.

Found in UNITY-20261202-006 (flaky `test-idle-monitor-dbus` of unity-settings-daemon), where a pure X11 probe on Xvfb
saw an alarm created right after an idle reset arrive late in 14 of 360 rounds (0 of 360 with a 20 ms delay).

## Mechanism (from code, xorg-server 2:21.1.22-1ubuntu1.3+unity2, `Xext/sync.c`)

- `IdleTimeBlockHandler` decides whether the server sleeps with a timer for the IDLETIME counter's brackets. It arms
  no timer for the greater bracket in two cases:
  - the less branch (`less && idle <= *less`) is taken: only a 1 ms wakeup when `idle == *less`, nothing for
    `greater`;
  - the greater branch with `idle >= *greater`: an immediate wakeup only if a trigger is already true.
- The brackets come from `SyncComputeBracketValues` with the counter value at that moment. When they were computed
  from a value older than the idle time at block time (for example an alarm created right after an input reset:
  greater bracket 1 from a NegativeTransition-1 alarm, idle already >= 1 ms), no trigger is true and no timer is
  armed. The idle watch then waits for the next wakeup of the server from any other cause; that wakeup recomputes the
  brackets.
- In the Unity session the only X client of IDLETIME is unity-settings-daemon (`gsd-idle-monitor`): it holds a
  permanent NegativeTransition-1 alarm ("user active") and a PositiveTransition alarm per idle watch.
  cinnamon-session's presence uses the Mutter IdleMonitor D-Bus interface that unity-settings-daemon serves, so it
  has no X alarm of its own.
- Possible effect: after the user's last input, an idle watch (blank, presence idle and so the lock, dim, sleep) is
  armed only at the next X wakeup; if nothing wakes X for the whole timeout, it fires at the next wakeup, possibly the
  user's return.

## Existing fix

None (read-only sweep, 2026-12-12):
- xorg/xserver: the IdleTime functions are byte-identical in 21.1.22, `main` (2026-12-11), `server-21.1-branch`
  (2026-12-08) and the xwayland branches; the last logic changes are f36f5a65f and 06b87aa52 (2013, fdo bug 70476).
- XLibre: NULL checks only. Debian unstable (2:21.1.26-1), Ubuntu 26.10 (2:21.1.25-1ubuntu3): no patch to `sync.c`.
- No GitLab issue or MR and no Launchpad bug describes this race (closest: fdo #390, "Multiple xsync timers fail to
  fire", open since 2010). GitLab comments, Fedora and Arch were not checked.

## Measurements on target (passive)

bpftrace uprobes on Xorg by address (symbols from our +unity2 dbgsym, Build ID 09721c2b), nothing installed on target.
"Unarmed" = `IdleTimeBlockHandler` returned without `AdjustWaitForDelay` while the counter has a greater bracket; the
window ends at that counter's next `IdleTimeWakeupHandler`. Scripts and records are in [`records/`](records/).

| run | case | result |
|---|---|---|
| run1 | one keyboard input through uinput, then quiet, idle-delay 300 | IdleHint +300.0 s after the input, lock 1.0 s later; unarmed 0 of 18134 handler calls |
| run2 | 30 inputs (keyboard and 1 px mouse moves) every 7 s | unarmed 0 of 18201 |
| run3 | control: the UNITY-20261202-006 probe (alarm created right after `XResetScreenSaver`, 120 rounds) against the session X | unarmed 157, every window closed within 0-1 ms; 120 of 120 alarms on time |
| run4 | return from idle, idle-delay 30 s for the run: idle, lock, unlock, one input, 10 cycles | 5 valid cycles: idle +30.12..30.18 s after the input, lock 0.4-0.75 s later; unarmed 0 of 281839. In the other 5 the unlock right after the lock did not take (harness artefact) |
| run5 | 3000 s without input, default settings, session X and greeter X | idle at +298 s, lock; longest gap between X wakeups 59.98 s (session X) and 60.17 s (greeter X); unarmed 0 of 32025 |

The greeter on this target is lightdm-gtk-greeter (its configuration file sorts after unity-greeter's); it blanks
through the server screensaver and made no IDLETIME handler call in run5, so unity-greeter's own IDLETIME watch was
not exercised (backlog UNITY-20261212-017).

The target's clock was not synchronised during these runs (6 min 45 s behind builder at the end); every time in the
traces and state files is relative to the run start, and the absolute times in `records/` are target clock
(`records/notes-2.md`, "Clock").

## Decision

DEFERRED. Reopen if a late blank or lock is reported on real hardware, or if unity-greeter becomes the greeter.
A minimal patch exists as a prototype, [`records/proto/idletime-arm-greater.diff`](records/proto/idletime-arm-greater.diff):
the less branch also arms the greater bracket, and the greater branch wakes at once whenever idle has reached it. It
goes through the Design Challenger at the next xorg-server rebase; it is not built or published.

## Not covered

Real hardware (in a VM unity-settings-daemon does not blank, dim or sleep), unity-greeter's watch, the DPMS path,
other session setups.

## Records

[`records/`](records/) holds the working notes, the bpftrace scripts, the run scripts, the run records and the
prototype diff, copied unchanged from the task's working directory; [`records/SHA256SUMS`](records/SHA256SUMS) lists
them. They were kept out of the repository until 2026-12-12 and say "private" in their headers for that reason.
