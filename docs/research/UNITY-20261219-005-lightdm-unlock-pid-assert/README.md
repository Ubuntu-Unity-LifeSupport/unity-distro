# lightdm: a correct password at a lock greeter that has been up a while starts a new greeter (UNITY-20261219-005)

Owner: agent B (target2). Assigned by C on 2026-12-20, from an observation in UNITY-20261212-015.

```yaml
task: UNITY-20261219-005
title: a correct password at a lock greeter is accepted, then LightDM starts a new greeter instead of unlocking
package: lightdm 1.32.0-6ubuntu4+unity2 (live)
target_series: resolute
status: ALREADY_FIXED (FIXED_LOCAL by unity-session 49.4+unity12; R6 and R7)
```

## 1. The report

- At a LightDM lock greeter (lightdm-gtk-greeter, reached through light-locker) that had been up for about 13 minutes,
  the correct password was accepted.
- LightDM then logged the GLib assertion `'priv->pid == 0' failed`, and started a new greeter instead of returning
  to the session. The second attempt worked.
- It fails closed: the session stays locked. But the user sees a correct password "not work".

## 2. Reproduction (2026-12-20, target2)

target2 from Clean-2 with the live archive stack (logs/01): lightdm 1.32.0-6ubuntu4+unity2, light-locker
1.8.0-3ubuntu4+unity6, lightdm-gtk-greeter 2.0.9-0ubuntu3.1, unity-session 49.4+unity11. Cold boot with autologin.
Each run:
- `loginctl lock-session` on the seat0 session, which makes light-locker call LightDM `SwitchToGreeter`;
- a wait at the lock greeter;
- the password typed through VirtualBox.

Records: `/var/log/lightdm/lightdm.log` (LightDM's debug log) and, from R3 on, `busctl monitor --system` for login1 and
org.freedesktop.DisplayManager.

| run | lock | time at the greeter | passwords needed | notes |
|---|---|---|---|---|
| R1 (logs/02-04) | the first after a cold boot | 14 min | **3** | after each of the first two accepted passwords LightDM unlocked login1 session 3, switched to VT 7, stopped the greeter and its X server, and 0.1 s later created a new greeter and locked session 3 again; no `priv->pid == 0` assertion in the journal |
| R2 (logs/05) | the second of the boot | 67 s | 1 | |
| R3 (logs/06) | the third of the boot | 13.5 min | 1 | bus recorded the whole time: one `SwitchToGreeter` from light-locker at the lock, no other lock call in 13 min |
| R4 (logs/07-INVALID) | - | - | - | invalid: the script locked a fixed session number, which in that boot was the tester's own ssh session |
| R4b (logs/08) | the first after a cold boot | 60 s | 1 | bus recorded |
| R5 (logs/09) | the first after a cold boot | 14 min | **2** | bus recorded; see below |
| R6 (logs/10, 11) | the first after a cold boot, **unity-session 49.4+unity12** | 14 min | 1 | bus recorded; no light-locker call after the unlock |
| R7 (logs/12) | the first after a cold boot, unity-session 49.4+unity12 | 14 min | 1 | bus recorded; no light-locker call after the unlock |

R1-R5 ran with unity-session 49.4+unity11, the live version at the time; R6 and R7 with +unity12, published at 01:52Z
the same day. logs/10a is a light-locker `--debug` restart that was set up and then not used.

**R5, the cause on the bus.**
- Lock: login1 LockSession at 01:38:35, then light-locker's SetLockedHint. At +6.4 s light-locker calls LightDM's
  `Session0.Lock`. In the runs that needed one password, it used `Seat0.SwitchToGreeter` at about +10 s instead.
- Password at 01:52:47: LightDM UnlockSession at 47.98 and ActivateSession at 48.40.
- **At 48.80, 0.4 s after the session is back, light-locker calls `Seat0.SwitchToGreeter`.** LightDM starts a new
  greeter and locks the session again (LockSession 50.81).
- The second password works; light-locker only calls SetLockedHint.

## 3. Where the new greeter comes from (source, lightdm 1.32.0 + our patches)

- The normal return path is `greeter_start_session_cb` (src/seat.c:1117). It finds the user's running session
  (`find_user_session`), logs "Returning to existing user session", stops the authentication session, unlocks and
  activates the user session. The greeter is not resettable (`resettable=false` in the log), so it is stopped, and its
  X server with it.
- In R1, the next lines after "Display server stopped" are "Creating greeter session" and "Locking login1 session 3".
  `display_server_stopped_cb` (seat.c:452) would log "Active display server stopped, starting greeter" first, and it
  does not. So the new greeter came from `seat_switch_to_greeter` called from outside: a D-Bus `SwitchToGreeter` or
  `Session.Lock`, which LightDM does not log. light-locker is the only caller seen at the lock in R3 and R4b.
- light-locker (1.8.0 with our patches, `src/gs-manager.c`):
  - while it is active, its session is visible and the screen is not blank, it runs a 10 s timer
    (`gs_manager_timed_switch`);
  - when the timer fires, light-locker sends `SwitchToGreeter` (`src/gs-listener-dbus.c:139`), which is refused only
    when logind reports the session inactive.
  - A call 0.4 s after the authenticated unlock therefore means a timer that was due while the greeter was up fired
    before light-locker processed logind's Unlock.
- With unity-session 49.4+unity12, light-locker's start in a Unity session changed. In R6 and R7 its first lock used
  `SwitchToGreeter`, and no timer fired after the unlock.
- `priv->pid == 0` is checked in `session_real_start` (src/session.c:582) and `process_start` (src/process.c:199).
  **The assertion from the task title was not seen in any run.** The journal of every boot on target2 since
  2026-09-22 and lightdm.log have no such line (logs/13). The title comes from observations in another task, and the
  cause of that assertion stays open.

## 4. Existing fixes

Delegated search (2026-12-20):
- Upstream LightDM has two releases after 1.32.0, 1.33.0 and 1.33.1, and main up to 41aeddde (2026-11-23).
  - Nothing touches idle greeters, the return to an existing session, or this assertion.
  - 454756fc changes `seat_switch_to_greeter` to try an existing greeter first.
  - 29b06b45 is the SecureAttentionKey change.
- No report matches. The nearest are LP #1656399 (fixed in 1.21.5), LP #1403273 (fixed in 1.17.0) and LP #1821519
  (light-locker asks for the password twice after suspend; New, never reproduced).
- Debian sid has 1.33.1-5 and trixie 1.32.0-6; neither changelog has a related entry. Ubuntu's next series still has
  1.32.0-6ubuntu4.

Upstream: NOT_FOUND / NOT_FIXED.

## 5. Outcome

**ALREADY_FIXED, FIXED_LOCAL: unity-session 49.4+unity12** (UNITY-20261220-003, published 2026-12-20 01:52Z).
- The symptom, a new greeter after a correctly accepted password, reproduced twice on +unity11 (R1, R5).
- R5 shows the trigger: light-locker's `SwitchToGreeter` 0.4 s after the unlock.
- With +unity12, the same conditions needed one password in R6 and R7, with no light-locker call after the unlock.
- Not part of this outcome: the `priv->pid == 0` assertion named in the title was not reproduced. If it is seen
  again, its lightdm.log lines just before the critical show which caller reached `session_start` or `process_start`
  (section 3).

target2 was restored to Clean-2 and confirmed in the guest afterwards (logs/14).
