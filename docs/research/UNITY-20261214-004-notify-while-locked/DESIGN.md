# UNITY-20261214-004 design: hold notifications that arrive while the screen is locked

Decision (C, 2026-12-18; May delegated the choice to "what other systems do"; research in C's private backlog notes,
summarised in README section 3): option (b) in the GNOME/KDE form. Every major system keeps notifications that arrive
while locked. GNOME (since 3.14) and KDE (6.3+) show one summary after unlock instead of replaying a burst. Only
notify-osd and MATE discard them. No code before Design Challenger APPROVE. notify-osd +unity1 would be a new package
for us, so its first publication goes to May.

## Invariant

1. **Critical notifications: unchanged.** They are shown at once, also while locked.
2. **A non-critical notification that arrives while the screen is locked is never shown on the lock screen and is
   never silently lost.** It is either:
   - shown after unlock, itself or as part of one summary bubble; or
   - closed with a `NotificationClosed` signal (spec reason 1, expired, or 3, closed by a call), so its sender learns
     it will not be shown.
3. **After unlock, at most one bubble comes from the held set**:
   - exactly one held entry: that notification's own bubble;
   - two or more: ONE summary bubble, "N notifications while the screen was locked", naming the top senders.
   - Never several bubbles in a row.
4. **Nothing else changes:**
   - the do-not-disturb cases that are not a lock keep today's behaviour: fullscreen window, idle inhibit,
     xscreensaver, presence "dnd" (C: this task is only about the lock);
   - synchronous bubbles (volume, brightness) are not affected;
   - notifications while unlocked are not affected.

## Mechanism today (README section 2)

- `stack_notify_handler` builds the bubble and pushes it with `stack_push_bubble`.
- `stack_layout` (src/display.c) checks `dnd_dont_disturb_user()`. For a non-urgent bubble it deletes the list entry
  and unrefs the bubble, without sending `NotificationClosed`.
- `dnd_is_screensaver_active()` (src/dnd.c) calls `org.gnome.ScreenSaver.GetActive` synchronously every time.
  Both lockers on our stack own that name: light-locker, and Unity's lock screen when light-locker is not running
  (README, both measured).

## Change (notify-osd, as +unity1, a quilt patch)

1. **Split "locked" from the other do-not-disturb reasons.**
   - `dnd.c` gets `dnd_is_screen_locked()`, which is today's `dnd_is_screensaver_active()`: GetActive on
     `org.gnome.ScreenSaver`.
   - `stack_layout`:
     - if `dnd_is_screen_locked()` and the bubble is not urgent: move it to the held list (point 2) instead of
       discarding it;
     - otherwise the existing check stays: the other reasons still discard, as today.
   - Open for the DC: "locked" = GetActive on `org.gnome.ScreenSaver` (today's signal; with our lockers it is true
     only while locked) or logind's `LockedHint`. Proposal: GetActive. It is what notify-osd already trusts, it is
     what both lockers set, and it needs no new D-Bus dependency.

2. **Held list.** Per entry: id, sender (D-Bus unique name, for `NotificationClosed`), app_name, summary, body, icon,
   arrival time.
   - Not a live `Bubble`, so no GTK window is held. The existing FIXME in `stack_push_bubble` says heavy bubble objects
     should not pile up.
   - **Collapse:**
     - same replaces-id: the entry is replaced in place, as today's update of a visible bubble;
     - same app_name + summary: kept as one entry with the newest body and a count. The older entry's id gets
       `NotificationClosed` (reason 3) at once, so every id ever returned is either shown or closed.
   - **Age limit:** entries older than T are closed (reason 1) and dropped when the next entry arrives and at unlock.
     T is for the DC. Proposal: 4 h; GNOME's and KDE's summaries cover a whole lock.
   - **Count cap:** at most 50 entries. That is `MAX_STACK_SIZE`, the limit notify-osd already applies to its queue.
     Beyond it the oldest is closed (reason 1) and dropped.
   - Synchronous bubbles never enter the held list. Today's sync path does not go through the discard either.

3. **Unlock.**
   - Subscribe to `org.gnome.ScreenSaver.ActiveChanged(false)`. Both lockers emit it; Unity's
     `ScreenSaverDBusManager` and light-locker are to be verified on target.
   - Also check at the next `Notify` while the list is non-empty: GetActive false means unlocked. This covers a
     missed signal or a locker restart.
   - On unlock:
     - drop and close expired entries;
     - if 1 entry is left, build its bubble from the stored fields (same id, same sender) and push it as a new
       notification;
     - if 2 or more are left, push one summary bubble:
       - title "N notifications while the screen was locked";
       - body: up to three app names, by count then recency, e.g. "Thunderbird (3), Telegram (2), and 1 other";
       - icon: the notification icon theme's default;
       - every held id gets `NotificationClosed` reason 3. The summary has its own id; nobody waits for it.
   - The summary is a normal non-critical bubble with the normal timeout. Clicking it does nothing; notify-osd has
     no actions.

4. **Forced-quit work-around.** `_arm_forced_quit` quits when `stack->list` is empty, after id 500, against old leaks.
   It must also require an empty held list, or a quit while locked loses the held entries.

5. **Wording and translation.**
   - This notify-osd has no i18n at all: no po/ directory, no gettext calls. Its only user-visible text comes from
     clients.
   - The new strings would be the first, so the choice is for the DC:
     - (i) English only, as plain C strings, like the rest of notify-osd's behaviour;
     - (ii) add gettext with a `notify-osd` domain and a po/ directory, with translations to come later. That is a
       packaging change: intltool is already in Build-Depends, but the source has no po/;
     - (iii) avoid new text: show the newest held notification with "(+N)" appended to its title.
   - Proposal: (ii), with English as msgid and `ngettext` for N. Without (ii), (i) is acceptable for a first version
     in a Russian-locale session only if May accepts English. That point is for May through C.

## Tests

notify-osd's unit tests (`tests/test-modules`) are not run by the package (`override_dh_auto_test` is empty: "tests
require being run against a system install"). The Verifier runs them in a resolute chroot under xvfb. There are new
tests in `test-stack.c` for the held list:
- collapse by replaces-id and by app+summary;
- the age limit;
- the cap;
- 1 entry → its own bubble;
- 2+ → one summary;
- `NotificationClosed` for every id not shown.
D-Bus signal emission is checked through a seam or on target.

Mutations for the Verifier:
- remove the hold: the old discard comes back, so a test fails;
- replay all entries instead of the summary;
- skip `NotificationClosed` for collapsed entries;
- drop the age limit.

## Target checks

On target2 from Clean-2, with the live stack plus notify-osd +unity1, on cold boots, under light-locker and under
Unity's own lock:
- one normal notification while locked: shown after unlock, as itself;
- three from two apps: one summary after unlock, with the right count and app names;
- `NotificationClosed` for every held id, in dbus-monitor;
- critical: shown at once, as today;
- replaces-id while locked: one entry;
- fullscreen DND, a video player in fullscreen with no lock: discarded as today;
- a volume OSD while locked: unchanged;
- 60 notifications while locked: the cap holds and memory is bounded;
- suspend under 5 min with a held entry, then unlock: the summary or bubble appears;
- the expiry and age limit, with a short value in a test build only.

## Risks

- A summary bubble after every unlock that had notifications. That is the GNOME/KDE behaviour C chose.
- Memory: at most 50 small records.
- `ActiveChanged` not emitted by one locker: covered by the GetActive check at the next `Notify`. The target check
  shows whether that fallback is ever needed.
- Privacy: nothing is shown on the lock screen. The summary names apps, not contents, which matches GNOME's lock-screen
  default.
