# UNITY-20261223-021: light-locker, locks that came late or not at all

Package: light-locker 1.8.0-3ubuntu4+unity9 (on the published +unity7). The version +unity8 in the changelog was
built and tested but not released; its changes are part of this release.

This is the card of the whole release. It also covers UNITY-20261220-008, UNITY-20261222-013 and UNITY-20261223-019,
which have short cards of their own, and patch 0018 of UNITY-20261222-008.

## What changes for the user

- A session that is left idle is now locked on time also while a text console is in front. Before, the lock came only
  after the return to the session, or a full idle time after it.
- With Unity's log-out, restart or shut-down dialog open, a lock closes the dialog, as its close button does, and the
  session is locked. Before, light-locker waited about 12 s for the keyboard, answered nothing in that time, and a
  suspend was held up.
- A lock that could not be taken while another console was in front is made good when the session comes back.
- The idle lock follows the settings Unity uses (idle time, lock on or off, lock delay). Programs that hold off the
  idle state, such as a video player, still do.

## What one will notice

- A session left for longer than the idle time is locked when one comes back from a text console, also after work
  there: the graphical session got no input in that time.
- After such a lock the screen stays black for about 12 s at the return before the login screen comes, and keys do
  nothing in that time. (The changelog says 11 s: that is when light-locker asks for it.) This is an existing wait of light-locker for a session that was locked while hidden; it is
  now met more often. See "Known limits".
- The new version runs from the next login. lightdm +unity4, which it needs, takes effect after a reboot, so reboot
  after installing.

## Causes and changes

| Patch | Cause | Change |
|---|---|---|
| 0014 (UNITY-20261220-008) | While another program held the keyboard, light-locker tried for about 12 s with its main loop stopped. The suspend delay was given up only when the lock window was up. | In a Unity session the keyboard is tried for at most 1 s. One request to the display manager is pending at a time. The suspend delay is given up when the session is safe, at the latest after 2 s, and taken again at the resume. |
| 0017 (UNITY-20261222-013) | Unity's dialog holds the keyboard and closes only when logind asks the session to lock. Nobody asked before the switch to the login screen. | When the keyboard is taken, light-locker asks logind to lock its own session and goes on trying within the same second. |
| 0018 (UNITY-20261222-008) | The black cover's time was counted from an earlier return. | It is counted from the last return. |
| 0019 (UNITY-20261223-019) | A lock that failed while the session was not visible was forgotten. | It is remembered and taken at the return. |
| 0020 (this task) | In a Unity session the shell turns "idle" into a lock, but it does not run while the session is not in front. | light-locker follows the session manager's idle state itself and takes the lock while the session is not in front. In front, the shell does it as before. |
| 0021 (this task) | With late locking, a lock put off until the screen comes back on could be sent once more after another lock had been sent. | The put-off lock is forgotten when a lock is sent. |

0020 guards against the shell's stall; it does not repair it. On other desktops 0020 and 0017 do nothing, and the 1 s
limit of 0014 does not apply; 0018, 0019, 0021 and the rest of 0014 are not tied to Unity.

## Tests

`make check` in the package build: 7 of 7 test programs. Hand-made faults in the new functions of 0020 and 0021 were
caught 23 of 23, in 0019 9 of 9, in 0017 7 of 8 (the one left differs only after a suspend). 0021 is shown by its unit
test only; its row on the machine looked the same with and without it.

On a test machine (VirtualBox), light-locker +unity9 with lightdm +unity4 unless said:

| Row | Result |
|---|---|
| Idle while a text console is in front | locked there: within 1 s of the idle state with lock delay 0, after 4.9 to 5.6 s with lock delay 5 |
| The same on the published +unity7 | not locked there; locked 10.4 s after the return (1 run) |
| Idle held off by a program; lock switched off in the settings; lock switched off by the administrator; return during the lock delay | no lock, as it should be (1 run each) |
| Return after such a lock, login screen, password | one password, stays open: 20 of 20 |
| Lock, 16 s at the login screen, password | stays open: 5 of 5 |
| Lock with the log-out dialog open (the +unity8 builds) | dialog closed, session locked, one password: 5 of 5 |
| Suspend with the log-out dialog open, 20 runs | 19 locked in the session before the sleep; in 1 the dialog closed too late and the lock went through the login screen |
| Lock asked for while a text console is in front, dialog open | taken at the return, one login screen, one password (1 run) |
| Two lock requests in a row; second lock over a login screen; suspend twice; lock just before a suspend | one login screen, one password (1 run each) |
| Lock delay 5 s, four forms, 3 runs each (6 on +unity9, 3 on +unity8, 3 on the published +unity7) | no lock right after the unlock, 12 of 12 |
| Xfce (the +unity8 builds): lock, suspend, lock while another console is in front | locked; the last one at the return |
| Lock, return, password, counted with a recorder on the system bus (unity +unity30) | 301 of 301 open after one password, no second lock; light-locker answered every session change, the slowest after 1.1 s; every console switch completed |

Details: gate/target-test.txt.

## Known limits

The first costs time only; the next four end with one lock or one password too many, not too few; the last means that
the lock comes that late. light-locker +unity10 is written, not released; it shortens the first to a few seconds and ends
the second and third.

- **The wait at the return.** After a lock, the login screen comes 11.0 to 13.2 s (301 counted returns) after the return to the session. A
  version with a short wait was built for this release and taken out: together with a leftover idle timer of Unity it
  locked the session again right after the password in 2 of 30 runs (0 of 20 without it). That timer is repaired in
  unity +unity27 (UNITY-20261224-004).
- **Unlocked within a second of the lock.** If a program unlocks the session within about a second after it was locked,
  the login screen still comes once and asks for the password (3 of 3). A person at the login screen cannot be that
  fast.
- **Late locking on other desktops.** On Xfce with late locking, a session that is unlocked while its lock is still put
  off is locked at the next key (3 of 3).
- **Suspend with the dialog open** is a race against the shell. When the dialog closes too late, the session is behind
  the login screen instead of the lock window. Lost 1 time in the 20 runs above, and once before with other work on the
  host.
- **A stall of light-locker.** Once, with a test build that is not released, light-locker did nothing for 21 s; the
  login screen then came up once more after the unlock and asked for the password again. The cause is not known.
  In the 301 counted unlocks of this version it never took longer than 1.1 s.
- Outside Unity a lock made good at the return takes as long as light-locker's old wait, 8 to 13 s on the test machine.

Not tested: real hardware, the laptop lid, two screens, guest sessions, a suspend while a text console is in front (the
test machine's X server does not survive it), the restart and shut-down forms of the dialog (the same code), a
lock at the end of a lock delay other than 0 and 5 s. All figures are from one virtual machine.

An independent review is in [verifier.md](verifier.md).

## Cards of the other tasks in this release

| Task | Change | Card | sha256 of the card |
|---|---|---|---|
| UNITY-20261220-008 | patch 0014 | [README](../UNITY-20261220-008-light-locker-bounded-grab/README.md) | `83b796aaefba9ef573b12d6cb77b3e1657e6acb3fcd2d571c43287b8f25c3c12` |
| UNITY-20261222-013 | patch 0017 | [README](../UNITY-20261222-013-lock-with-dialog-open/README.md) | `143f7839d5f10607b72f85f06d4d7efe4f75c7d5fab4ff73b62d33cdc7eb613b` |
| UNITY-20261223-019 | patch 0019 | [README](../UNITY-20261223-019-lock-while-away/README.md) | `00ef33d334a169b6572beccb8b5ced45a2cee0376fd3417a658e3824e358c79a` |

## Publication

- Source: commit 479a6f6 on Ubuntu-Unity-LifeSupport/light-locker branch `b/UNITY-20261223-021`, on the published
  +unity7 9f62f80.
- Build: build-gate/ (chroot snapshot 20261218T000000Z, no extra packages).
- Needs lightdm (>= 1.32.0-6ubuntu4+unity4~), which is published first.
- Database backup: `/home/claude/backups/UNITY-20261223-021-20261229T140657Z`, 15 files, complete, equal to live; list sha256 `b356c2a15e0f1ab8858044d45b43796b5e18a31a9416606d2d2df5f60c297ca6`.
- Snapshot `unity-resolute-20261223-021`: the live `unity-resolute-20261222-001` plus the source, one .deb and one .ddeb
  of +unity9, nothing removed or changed (gate/snapshot-diff.txt); pool files equal the manifest (gate/pool-check.txt).
- New binary names against the live publication: none.
- Published 2026-12-29T14:33:02Z. A first run at 14:16Z ended without a change, because the signing service did not answer in
  time. Check on the target after a reboot: PASS (gate/target-verification.txt).
- Correction, 2026-12-29: "no new crash file" in gate/ rests on file names alone, and a second crash of the same program
  keeps the name. The saved journals of both boots of the check after the publication show no segfault and no end of the
  desktop's service; they would not show another kind of end of a smaller program.
