# A second password after a lock request while locked (UNITY-20261220-007)

Owner: agent B (target2). Assigned by C on 2026-12-20, as a follow-up of UNITY-20261219-005, from observations in
UNITY-20261220-004.

```yaml
task: UNITY-20261220-007
title: after a lock request arrives while the session is already locked, LightDM brings the greeter back after a
  successful unlock and a second password is needed
package: light-locker / lightdm (live stack)
target_series: resolute
status: NOT_REPRODUCED on the live stack; the observations came from a unity test build that was not shipped
```

## 1. The report

In 3 of 4 runs of the following sequence, LightDM brought a new greeter back 12-28 s after a successful unlock, and a
second password was needed:
- lock;
- a logout request while locked (`cinnamon-session-quit --logout`, then Unity's RequestLogout);
- `loginctl lock-session` again while still locked;
- the password at the greeter.

## 2. Runs on the live stack (2026-12-20, target2)

target2 from Clean-2 with the live archive stack (logs/01): unity +unity23, unity-session 49.4+unity12, light-locker
+unity6, lightdm +unity2. A cold boot with automatic login. The sequence is `fix/seq.sh`. The session bus and the
system bus (login1 and DisplayManager) were recorded across the run. `fix/check.sh` watches VT, Active, LockedHint and
the greeter for 40 s after the password and lists the lock calls.

| run | passwords | after the unlock (40 s) |
|---|---|---|
| Q1 (logs/02, 03) | 1 | VT 7, Active, LockedHint no, no greeter; no lock call on either bus after UnlockSession |

Two more runs of the sequence in the same boot also needed one password, with no greeter coming back within 40 s.

## 3. Where the report came from

- The runs in the report were made on target-desktop with a first test build of unity +unity24 (UNITY-20261220-004,
  build bf8f0eae), not the live +unity23.
- That build's new handler cancelled and hid an end-session dialog shown under the lock. The same handler caused the
  compiz crash that UNITY-20261220-004 then fixed.
- On the fixed build (e68e1091), the owner's four runs of the sequence each needed one password, with the session
  still active 32 s after the unlock.
- So the extra greeter is tied to that unreleased handler. It does not appear on the live stack (section 2) or on the
  fixed build.

## 4. Outcome

**NOT_REPRODUCED** on the live stack.

**Rerun on unity +unity24** (live since 2026-12-20 04:59:39Z; logs/08-10): target2 from Clean-2 with the live
archive, unity 7.7.1+26.04.20260306-0ubuntu3+unity24; the same sequence (R24). One password; no greeter within 40 s
after the unlock; no lock call on either bus after UnlockSession.

