# UNITY-20261214-004 design: hold notifications that arrive while the screen is locked

Decision (C, 2026-12-18; May delegated the choice to "what other systems do"; research in C's private backlog notes,
summarised in README section 3): option (b) in the GNOME/KDE form. Every major system keeps notifications that arrive
while locked. GNOME (since 3.14) and KDE (6.3+) show one summary after unlock instead of replaying a burst. Only
notify-osd and MATE discard them. No code before Design Challenger APPROVE. notify-osd +unity1 would be a new package
for us, so its first publication goes to May.

Revision 2 addresses dc-round1.md (REVISE, required changes A-K). Revision 3 addresses dc-round2.md points 1-5
(cited as R2.n) and takes its points 6-9 as conditions (section "Conditions from DC round 2").

## Invariant

"Locked" here means what `org.gnome.ScreenSaver.GetActive` reports: true while the screen is blanked or locked. In
Unity, `IsActive()` covers both; with light-locker, the screen is locked. Nobody is reading the screen in either state
(DC 9).

1. **Critical notifications: unchanged.** They are shown at once, also while locked.
2. **A non-critical, non-synchronous notification that arrives while locked is never shown on the lock screen and is
   never silently lost.** Every id notify-osd returned for it ends in one of two ways:
   - **shown after unlock**: as its own bubble, or counted in the one summary bubble;
   - **closed with `NotificationClosed`**, with reason
     - 1 (expired) when notify-osd closes it itself: collapsed, aged out, over the cap, folded into the summary, or
       discarded at release because another do-not-disturb reason is active;
     - 3 when the client called `CloseNotification` (DC 8, F).
3. **After unlock, at most one bubble comes from the held set**:
   - one entry: its own bubble;
   - two or more: ONE summary.
   - Never several in a row. That includes non-urgent bubbles that were queued behind a visible one at the lock
     (DC 2, A).
4. **Unchanged:**
   - the other do-not-disturb reasons (fullscreen window, idle inhibit, xscreensaver, presence "dnd") still discard,
     but now with `NotificationClosed` reason 1 (DC G; this also fixes the side finding in README section 4);
   - synchronous bubbles (volume, brightness);
   - everything while unlocked.

**Known limits** (DC 9, 12):
- A bubble already on screen when the lock starts times out behind the lock, with reason 1 as today.
- Held entries are lost if notify-osd crashes or the session ends while locked. That is best effort, as GNOME's
  in-memory queue is.

## Change (notify-osd +unity1, one quilt patch)

1. **New module `src/held.c` / `held.h`** (DC J).
   - Plain GLib: no GTK, no D-Bus. The clock (`CLOCK_BOOTTIME`, DC 10) and the close-signal sender are injected
     callbacks.
   - It owns the held list. Each entry holds (DC B):
     - id and sender (D-Bus unique name);
     - app_name and summary;
     - body, capped at 1024 bytes;
     - icon name;
     - a pixbuf icon reference scaled to the bubble icon size (about 48 px, at most about 9 KB). An `image_data`
       avatar is not kept at full size (DC 11);
     - urgency;
     - the append flag;
     - an arrival count;
     - the arrival time.
   - Operations:
     - `held_add(...)`: returns the id;
     - `held_replace(id, sender, ...)`;
     - `held_close(id, reason)`;
     - `held_expire(now)`;
     - `held_take()`: returns either the one entry, or a summary (count, top senders) and the list of ids to close.

2. **Hold where the notification is first seen** (DC 2, 3, A, B, C, D; R2.1-R2.3).
   - **The decision** is taken in `stack_notify_handler`. It uses the raw arguments and hints, right after the
     dialog check and before any live-bubble lookup, `bubble_new` or append merge.
   - **Hold-eligible:** locked, urgency below critical, not synchronous, not turned into a dialog.
   - **The held path builds no Bubble.** It calls `dbus_g_method_return` with the id and returns early, before the
     `FORCED_SHUTDOWN_THRESHOLD` check, which dereferences the bubble.
   - **Replaces-id on the held path:**
     - same sender as a held entry: update that entry in place;
     - another sender: treated as id 0 (DC C);
     - an id that belongs to a live bubble (visible or queued behind the lock): today's in-place live update, unchanged.
   - **Collapse** by sender + app_name + summary. The older id gets reason 1. With the append flag, the body is joined
     to the held entry's body, within the cap. That append keeps the entry's id and closes nothing, as the live append
     path does today. Appends only ever match held entries.
   - **Cap.** `MAX_STACK_SIZE` counts only `self->list`, so it does not limit the held path. The held list has its
     own cap of 50.
   - **One id allocator** (R2.2). `stack_alloc_id()` in stack.c skips ids in `self->list` and in the held list. Both
     `stack_push_bubble` and the held path use it.
     - A held notification with replaces-id 0, or with an unknown id, always gets a fresh allocated id. It never
       keeps the client's unknown value. That way a released entry can never collide with a live bubble.
   - **Held lookup on every Notify,** not only on hold-eligible ones. When a critical, synchronous, or unlocked Notify
     carries a replaces-id equal to a held id:
     - same sender: the held entry is removed silently and the notification goes live with that id;
     - another sender: id 0.
   - **Bubble gets an `app_name` field and getter** (R2.3), set in the handler. The summary then has names for
     bubbles moved into the held list at `ActiveChanged(true)` or by the `stack_layout` safety net.
   - **Stored fields:** id, sender, app_name, summary, body, icon name or an opaque pixbuf with its free function,
     icon-only flag, urgency, append flag, count, arrival time (`CLOCK_BOOTTIME`).
     - The body is capped at 1024 bytes, and summary and app_name at 256 bytes each, all cut on a UTF-8 boundary.
   - **`stack_layout` safety net:** if the head is non-urgent and GetActive says locked, the head moves into the held
     list instead of being discarded.
   - **At `ActiveChanged(true)`:** every bubble in `self->list` that is not `bubble_is_visible()`, not urgent, not
     synchronous and not the summary moves into the held list. Those bubbles hold no display slot. They are removed
     with delete-link and unref, the same pattern as today's discard.
   - **One GetActive per layout:** `dnd_dont_disturb_user` becomes a reason result (locked / other / none), and the
     value is reused for the Notify that computed it (DC I).

3. **`CloseNotification` on a held id** removes it and sends reason 3 to its sender (DC E).

4. **Unlock** (DC 9, I).
   - Subscribe to `ActiveChanged` through a dbus-glib name proxy for `org.gnome.ScreenSaver`. That follows the owner,
     so only the current locker's signal counts. Unity emits the signal from its own object even when light-locker
     owns the name.
   - While the held list is not empty, also check GetActive every 60 s. A missed signal then cannot hold entries for
     hours.
   - At unlock:
     - `held_expire`;
     - if another do-not-disturb reason is active (fullscreen, idle inhibit, presence "dnd"): send reason 1 for every
       held id and push nothing (DC G);
     - else if one entry is left: push it as a normal bubble with its id and sender;
     - else: send reason 1 for all held ids and push one summary bubble (DC F).

5. **Summary bubble** (DC 7, 11, 13; H).
   - It has no sender. The guard sits in `dbus_send_close_signal` itself: if `dest` is NULL, return. That covers
     bubble.c (both close paths), `stack_close_notification_handler` and the release paths together (R2.4).
   - It is marked as the summary. It is never moved into the held list (R2.5). At a re-lock before it is shown, its
     count and per-app tallies fold back into the held list's carried tallies. The next summary counts them, and the
     summary bubble itself is dropped. Its ids were already closed at release.
   - Title: `ngettext("%d notification while the screen was locked", "%d notifications while the screen was locked", n)`.
   - Body: up to three app names, by count then recency, each markup-escaped, with "(N)" for repeats and "+M" for the
     rest. For example "Thunderbird (3), Telegram (2) +1". "+M" avoids "and M others", which does not inflect.
   - Icon: the default notification icon of the theme.

6. **Translation, option (ii) with Russian in the same patch** (DC 13).
   - `AM_GNU_GETTEXT([external])` and `AM_GNU_GETTEXT_VERSION`, `po/` with `POTFILES.in`, `LINGUAS` (ru) and
     `ru.po`.
   - `SUBDIRS` gains po. `main.c` gets `setlocale`, `bindtextdomain` and `textdomain`. The `notify-osd.mo` file goes
     to /usr/share/locale.
   - dh-autoreconf already runs autopoint. Build-Depends gains gettext, if it is not pulled in already.
   - Only the two new strings are translated; notify-osd had no user-visible strings of its own before.

7. **Forced quit** (DC 12). `_arm_forced_quit` also needs an empty held list.

8. **Limits** (DC 10, 11).
   - At most 50 held entries, as the held list's own named constant (`MAX_HELD`). It is not the live `MAX_STACK_SIZE`.
     Above that, the oldest gets reason 1.
   - Entries older than 4 h (`CLOCK_BOOTTIME`) get reason 1. Expiry runs at each hold and at unlock.

## Tests (DC 14, J)

**`tests/test-held.c`** (GLib only, fake clock and fake close sender), built and run in `override_dh_auto_test`. The
other notify-osd tests stay out of the build, as they need a session bus and X. It covers:
- add, update by replaces-id (same sender), and a foreign sender's replaces-id treated as new;
- collapse, with the append join and its cap;
- the cap;
- the age limit, including a jump in the boot clock;
- `held_take` with 1 entry and with 2+;
- the summary text: plural forms, escaping, top-3 ordering, "+M";
- `held_close` with reason 3 from a client;
- a close reason recorded for every id that is not shown.

**Mutations** (the Verifier makes each one fail a test):
- hold off, so the old discard returns;
- replay all held entries instead of the summary;
- no close for collapsed entries;
- no age limit;
- reason 3 instead of 1;
- no sender check on replaces-id;
- hold only the head of the queue (checked on target, it is in stack.c).

**`tests/test-modules`** under xvfb plus `dbus-run-session`, run by the Verifier in a resolute chroot.

## Target checks (DC K)

On target2 from Clean-2 with the live stack plus notify-osd +unity1, on cold boots, under light-locker and under
Unity's own lock, with dbus-monitor on `org.freedesktop.Notifications` and `org.gnome.ScreenSaver`.

**Basic cases:**
- one normal notification while locked: shown after unlock, itself;
- three from two apps: one summary, with the right count and names;
- the Russian locale: the summary is in Russian;
- `NotificationClosed` (reason 1) for every id in the summary;
- critical while locked: shown at once;
- a critical bubble still visible at unlock while entries are held: no burst, only one summary after it.

**Clients:**
- replaces-id while locked, from a music player: one entry;
- a replaces-id update from another sender: not merged;
- an append-hint client;
- `notify-send --wait` while locked: it returns at unlock;
- `CloseNotification` on a held id: reason 3.

**Timing:**
- a bubble visible at the moment of lock;
- a Notify 0-1 s around the lock and around the unlock.

**Lockers and blanking:**
- blank without lock (light-locker's delayed lock, or Unity's blanking): released on wake;
- light-locker's `ActiveChanged` true and false across the greeter VT switch, with only the owner's signal acted
  on, in dbus-monitor.

**Other do-not-disturb reasons and unchanged paths:**
- fullscreen video or an idle inhibit active at unlock: reason 1 for all, nothing shown;
- fullscreen do-not-disturb without a lock: discarded as before, now with reason 1;
- a volume OSD while locked: unchanged.

**Limits:**
- 60 notifications while locked: cap at 50, and memory bounded;
- suspend under 5 min with held entries, then unlock;
- the age limit: unit test only, plus a test build with a short limit if the Verifier wants it on target.

## Risks

- A summary bubble after each unlock that had notifications. That is the chosen GNOME/KDE behaviour.
- The patch is larger than a typical carried fix: a new module, gettext, and a ru.po. notify-osd upstream is
  inactive, so we carry it for as long as Ubuntu Unity ships notify-osd.
- Privacy: nothing is shown on the lock screen. The summary names apps only, after unlock.

## Conditions from DC round 2 (dc-round2.md 6-9; binding the implementation and the Verifier)

- **Name proxy.** `dnd.c` already holds a `dbus_g_proxy_new_for_name` proxy for `org.gnome.ScreenSaver`.
  `ActiveChanged` is added and connected on that proxy. The bus delivers signals on a well-known-name match only from
  the primary owner.
- **Release triggers.** Any GetActive=false seen while entries are held triggers the release, not only the 60 s poll
  or the signal.
- **Markup.** App names are markup-escaped in the summary body.
- **held.c** keeps the pixbuf as an opaque pointer plus a free function, so test-held links GLib only.
- **Tests.** `test-held` is added to `check_PROGRAMS`/`TESTS`. `debian/rules` runs only
  `$(MAKE) -C tests check TESTS=test-held`, under a `nocheck` guard. The autopkgtest's full `make check` also runs it.
  test-held runs in the C locale, so its plural checks are for English.
- **Gettext.** The patch carries:
  - `po/Makevars`, `po/Makefile.in` in `AC_OUTPUT`, `GETTEXT_PACKAGE` and `-DLOCALEDIR`;
  - `bindtextdomain`, `bind_textdomain_codeset(..., "UTF-8")` and `textdomain` in main.c;
  - `ru.po` with the 3-form Plural-Forms header and `%d` in every form, passing `msgfmt -c`.

  The Verifier confirms in the build log that `./autogen.sh` (gnome-autogen.sh) ran autopoint and generated
  `po/Makefile`, and that `notify-osd.mo` (ru) is in the .deb.
- **Target.** notify-osd's own debug log (`G_MESSAGES_DEBUG`) runs next to dbus-monitor, to show which locker's
  signal it acted on.

## DC round 3: APPROVE with conditions (dc-round3.md 6-11; binding)

- **Carried tallies.** A release counts carried tallies plus entries. Any carried tally means a summary, also with 0
  or 1 entries. A discard for another do-not-disturb reason clears them. The age limit applies to carried tallies too.
  test-held covers this.
- **Safety net.** The `stack_layout` safety net treats a summary at the head with fold-back, never with a hold.
- **Live bubble from another sender while locked.** A hold-eligible Notify whose replaces-id hits a live bubble of
  another sender becomes a new held entry with a fresh id.
- **Forced-quit threshold.** The memory-leak work-around is armed when the allocator first hands out an id of at
  least `FORCED_SHUTDOWN_THRESHOLD`, whether that id goes to a live or a held notification. It is one-shot.
  `_arm_forced_quit` still waits for both lists to be empty.
- **Held cap.** `MAX_HELD` (50) is its own constant.
- **More mutations for the Verifier:**
  - drop the NULL-dest guard;
  - let held entries keep the client's unknown id;
  - re-hold the summary.
