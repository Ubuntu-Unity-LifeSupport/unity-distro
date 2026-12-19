# UNITY-20261214-004: a notification sent while the screen is locked is not shown after unlock

Report: on published unity +unity19, a notification sent while the screen was locked did not appear after unlock in 2
of 3 runs.

## 1. Reproduction (2026-12-18, target2 from Clean-2)

Stack: the live archive (unity +unity22), and notify-osd 0.9.35+20.04.20191129-3 and libnotify-bin 0.8.8-1 from
resolute (logs/01-setup.txt). The apt-daily timers were disabled for the test boots. Each run used `fix/notify.sh`:
- lock with `loginctl lock-session`, then wait 5 s;
- `notify-send -u URGENCY`, then wait 3 s, then unlock;
- count notify-osd's visible windows 1 s and 6 s after unlock.
dbus-monitor recorded `org.freedesktop.Notifications` and the `org.gnome.ScreenSaver.GetActive` calls (`logs/*-dbus.txt`).

| boot | locker (`org.gnome.ScreenSaver` owner) | normal | low | critical | unlocked control |
|---|---|---|---|---|---|
| 1, 17:57:48Z | light-locker | not shown 3/3 | not shown 1/1 | shown 1/1 | shown 2/2 |
| 1 | Unity (compiz), light-locker stopped | not shown 2/2 | not shown 1/1 | shown 1/1 | shown 1/1 |
| 2, 18:07:14Z | light-locker | not shown 3/3 | - | shown 1/1 | shown 1/1 |

It reproduces every time: a non-critical notification sent while locked never appears, with either locker. A critical
one does appear, and it is still on screen after unlock. (Boot times are UTC; the logs carry the guest's local time,
UTC+2.)

## 2. Where it is lost: notify-osd drops it on purpose

- In every run, notify-osd (pid 2149, bus name :1.39) received the `Notify` call. It then called
  `org.gnome.ScreenSaver.GetActive`. The reply was `true` in all 9 locked runs (n1-n3, l1, k1, u1-u4) and `false` in
  the control (logs/12).
- No `NotificationClosed` signal followed for any dropped notification.
- The code: `src/display.c`, `stack_layout()`. When `dnd_dont_disturb_user()` is true and the bubble is not urgent,
  it deletes the bubble from the stack list and unrefs it. The bubble is gone, not queued.
- `src/dnd.c` makes "do not disturb" true when any of these holds:
  - `org.gnome.ScreenSaver.GetActive` is true (light-locker or Unity's lock screen while locked);
  - xscreensaver is active;
  - idle is inhibited;
  - one fullscreen window is present;
  - online presence is "dnd".
- So it is neither Unity's lock screen suppressing the bubble nor an expiry timer running while it was hidden. The
  bubble was never created on screen.

The earlier "2 of 3" fits this. A notification sent before GetActive turns true (just before the lock completes), or
a critical one, is shown. That run's record does not say which it was.

## 3. Upstream and Ubuntu

From a delegated read-only search: the git-ubuntu import of notify-osd, the Launchpad API, and the Wayback copy of
wiki.ubuntu.com/NotifyOSD.

**Intended in code.**
- 0.8-0ubuntu2 (Feb 2009) already defines "screensaver active or screen locked → do not disturb".
- 0.9.6-0ubuntu1 (19 Mar 2009) added the real GetActive check, and the discard of non-urgent bubbles in
  `stack_layout()`.
- The discard code has not changed since, up to 0.9.35+20.04.20191129-4 (the next Ubuntu series, Debian sid).
  Resolute's -3 carries only a build fix.
- notify-osd's author described the suppression as intentional (LP #428509, 2009).

**The spec is not consistent.**
- The NotifyOSD spec's "Do not disturb mode" section says non-critical notifications "should be queued as normal" and
  shown when the inhibition ends.
- Its queue section says they are discarded after 30 s.
- For messages left while away, it asks for a separate "While You Were Out" dialog.
- The code does none of these.

**No report.** No Launchpad bug covers "lost while locked". Related bugs: LP #428509 (DND design, In Progress since
2009), #372789, #1440825.

**No variant queues.** No fork, Debian version or Ayatana variant queues notifications during lock instead of dropping
them.

**For comparison, other daemons:**
- GNOME Shell holds notifications in its queue while locked and shows them after unlock.
- dunst holds them while paused.
- xfce4-notifyd keeps them in its log.

## 4. Assessment

The loss is notify-osd's designed do-not-disturb behaviour, present in every version. Ubuntu Unity inherits it
unchanged. Showing these notifications after unlock would be a behaviour change in notify-osd, not a bug fix: queue
non-critical bubbles while GetActive is true, then lay them out when it turns false.

Side finding: the dropped notifications get no `NotificationClosed` signal. The freedesktop notification spec expects
one for every closed notification, so a client waiting for it waits forever. It is low impact and recorded here only.

## 5. Implementation, build and target test (2026-12-19)

**Code.** notify-osd `b/UNITY-20261214-004` (github.com/Ubuntu-Unity-LifeSupport/notify-osd, created for this task)
at `6b76c9b`: quilt patch `debian/patches/0002-Hold-notifications-that-arrive-while-the-screen-is-l.patch`, plus
debian/ (Build-Depends autopoint and gettext, test-held in `override_dh_auto_test`, changelog
0.9.35+20.04.20191129-3+unity1). Design: DESIGN.md revision 3 with DC rounds 1-3. Patch review: dc-patch-round1.md
(REVISE) and dc-patch-round2.md (APPROVE).
- Round 1 caught a startup blocker: the ActiveChanged watch registered the bus name before main did, so notify-osd
  quit. Fixed: `stack_watch_screen_lock` runs after the name is registered.
- Round 1 also caught a double lock read, GetActive on every Notify, a lost id on an append collapse, and the discard
  close being sent before the Notify reply. All fixed.

**Builds.**
- Run 1: no orig tarball next to the tree.
- Run 2: dnd.c lacked `#include "dnd.h"`.
- Run 3: OK, source d7b8136, superseded.
- Run 4 (build-unity1-b), source 6b76c9b:
  - tarball 20261218T000000Z;
  - test-held PASS (13 cases);
  - `ru/LC_MESSAGES/notify-osd.mo` is in the deb;
  - deb sha256 80841e91c4d41b0a3b6769ad5c2d2b6c5ae42f89bdd21221ab11f41c3c8c9a20.
- Run 5 (build-unity1-c), source 8bea43c (after Verifier pass 1; dc-patch-round3 APPROVE, dev/smoke-04):
  - expiry at each hold, as DESIGN §8 says, and three more test-held cases (discard closes, replace and append refresh the age);
  - tarball 20261218T000000Z;
  - test-held PASS (16 cases);
  - deb sha256 1730547da678b6f3f7decc93ee85297bfd158e85f27fd84a4b1760e41fc86ebf. This is the candidate; runs 1–4 are superseded.

**Dev-chroot smoke test** (dev/, smoke-03; smoke-01 and smoke-02 are harness failures: missing GSettings schemas).
Setup: the built src/notify-osd under Xvfb and dbus-run-session, with a test-only `org.gnome.ScreenSaver` stand-in
(dev/ss-stub.c). 8 cases:
- the name is owned and the daemon stays alive;
- a held single and a summary work as designed;
- critical and synchronous notifications are not held;
- CloseNotification on a held id gives reason 3;
- the locker already active at startup works.

**Target.** target2 from Clean-2 (logs/40), with the live stack and the +unity1 deb (logs/41: dpkg -V clean, sha256 as
built), then a cold boot. Cases come from `fix/nt.sh` with the test client `nclient` (dev/nclient.c): one D-Bus
connection that prints Notify ids and NotificationClosed with times.

| case | light-locker (logs/50) | Unity's lock (logs/51) |
|---|---|---|
| 3 notifications from 2 apps while locked | nothing on the lock screen; at unlock all 3 ids get reason 1 together and one summary is shown (shots/50/ll-summary.png) | the same (shots/51) |
| a single one while locked | shown at unlock under its own id, reason 1 when it times out | the same |
| unlocked, ordinary | shown, reason 1 after its timeout | the same |
| critical while locked | shown at once, not held | the same |
| volume OSD (synchronous), unlocked and locked | id 0, shown, never held, not in a summary (stock behaviour for synchronous bubbles) | the same |
| replaces-id while locked, same sender | one entry, the id kept (8); shown at unlock | the same |
| CloseNotification on a held id | reason 3 at once; nothing at unlock | the same |
| re-lock with the summary queued behind a critical bubble | first unlock: a1 and b1 get reason 1, and the summary is queued; the re-lock folds it back; after the second unlock, one summary "3 … C, B, A" (shots/50/ll-relock-2.png) | the same |
| fullscreen window, no lock | discarded, reason 1 right after the Notify reply (an async-safe order) | the same |

**Real volume key** (`fix/volkey.sh`, logs/53, Unity's lock). XF86AudioRaiseVolume was pressed once while unlocked
and once while locked (LockedHint yes). unity-settings-daemon sent 2 Notify calls, both with
x-canonical-private-synchronous "volume", and 2 NotificationClosed followed. The unlocked press shows the volume
bubble (shots/52/vol-unlocked.png). The locked press is not held: nothing appears after unlock
(shots/52/vol-after-unlock.png).

Brightness keys take the same synchronous path in notify-osd (hint "brightness"). The VM has no backlight, so there is
no separate brightness run.

**After the first Verifier pass** (verifier.md; `fix/nt2.sh`, logs/54–61, shots/54–61), these were added on both lockers:
- fullscreen active at unlock: every held id gets reason 1 and no summary is shown;
- an ActiveChanged(false) from a connection that does not own org.gnome.ScreenSaver releases nothing;
- the re-lock summary is caught on screen under Unity's lock;
- bubbles queued behind a visible one at lock are held, and the visible one is not.

**Run 5 on target** (logs/62 install: dpkg -V clean, the installed binary matches the deb; cold boot; logs/63 light-locker, logs/64 Unity's lock; shots/63, 64):
- the ordinary lock → summary case: «3 уведомления…», «Chat (2), Mail», with all 3 ids closed at unlock;
- queued-behind and queued-visible: the bubble on screen at the lock stays live and times out on its own, while the queued ones are held and become «2 … C, B»;
- fullscreen at unlock: both ids get reason 1 and no summary is shown;
- re-lock: «3 … C, B, A» after crit2.
The 50-entry cap and the 4 h age limit remain unit-test only.

**Summary text, on screen:**
- ru (session locale ru_UA.UTF-8): «3 уведомления, пока экран был заблокирован», «Chat (2), Mail» (shots/50/ll-summary.png);
- en (notify-osd restarted with LANG=C.UTF-8, logs/52): "3 notifications while the screen was locked", "Chat (2), Mail"
  (shots/52/en-summary.png).

**Existing-fix recheck at gate time** (2026-12-19T17:30Z, rmadison):
- Ubuntu: resolute has -3; the next series, stonking and tenacious, have 0.9.35+20.04.20191129-4.
- Debian: stable has -2; unstable has -4.
- -4 changes only debian/tests, and its `stack_layout()` discard is unchanged (section 3), so no newer version fixes
  this. Our -3+unity1 sorts between -3 and -4.

**Known, recorded:**
- A bubble already on screen at the lock times out behind it (design).
- The body of a bubble moved from the live queue into the held list is filtered twice (dc-patch-round1 finding 6).
- The dnd.h include guard typo is left as found.
- DESIGN's target check with notify-osd's `G_MESSAGES_DEBUG` log was replaced by behaviour: a spoofed
  ActiveChanged from a non-owner releases nothing (logs/54, 56), and the name proxy followed the owner from light-locker
  to compiz in one process (logs/63, 64).
- Lock paths covered: light-locker and Unity's own lock, both owners of org.gnome.ScreenSaver. Not covered:
  unity-session's lock fallback (LightDM Session.Lock, used only when no screen locker has locked, for example a lock
  or suspend in the first seconds after login). It sets nothing on org.gnome.ScreenSaver, so bubbles that arrive
  while its greeter is up are shown on the hidden VT and expire, as with stock.
- Not run on target: notify-send --wait, an append client, Notify within 0–1 s of a lock or unlock, 60
  notifications, and suspend while held.
- Covered only by the unit test: the 50-entry cap and the 4 h age limit (expiry now also runs at each hold).

## 6. Gate (2026-12-19)

- aptly db backup: /home/claude/backups/UNITY-20261214-004-20261219T173230Z, list sha256
  f0361f9b19aa5f684b4b496ec08a3ffe4088eb3f546a59d218d016a9224bf258.
- `aptly repo add` of the run-5 .dsc, .deb and .ddeb (gate/repo-add.txt). Every pool file's sha256 equals the
  manifest (gate/pool-check.txt).
- Snapshot unity-resolute-20261214-004 on the live unity-resolute-20261218-001 (the latest publish record; the
  Packages files under /srv/aptly/public are unchanged since that publication). The diff (gate/snapshot-diff.txt) is
  only notify-osd, notify-osd-dbgsym and the source, all added.
- Version safety: SAFE (gate/version-safety.json, 17:34:56Z). The candidate is newer than resolute -3, and both
  binaries are apt's candidate at their own versions.
- Peer notice: ACK from A (gate/peer-ack.txt).
- Target test record: gate/target-test.txt.

## 7. Publication (2026-12-19)

- Published at 19:06:52Z (publish record UNITY-20261214-004, snapshot unity-resolute-20261214-004). It is the first
  publication of notify-osd, approved on the signer console (proposal 97399665b15497fd).
- Target verification from Clean-2 against the live archive: PASS (gate/target-verification.txt, live-01..03,
  live-shots/). target2 is back on Clean-2.

