# UNITY-20261214-003: Switch user from the lock screen's session menu does nothing

**Scope (widened, section 1):** indicator-session: direct user switching does nothing. This covers Switch Account on
the lock screen and the user items in both menus, and the user list's session state is wrong. The cause is that the
seat and session lookup uses only environment variables, which a systemd --user service does not have. The board
title is kept as first filed.

**Test-only change on target2:** a second user, t003u2 "Test Two", was created for the normal-panel cases. It is
removed with the rest of the test state when target2 is restored to Clean-2 at the end of the task.

```yaml
task: UNITY-20261214-003
package: indicator-session 17.3.20+21.10.20210613.1-0ubuntu5+unity1
stack: unity 7.7.1+26.04.20260306-0ubuntu3+unity21, unity-session 49.4+unity7, light-locker 1.8.0-3ubuntu4+unity6, lightdm 1.32.0-6ubuntu4+unity2, unity-greeter 25.04.1-0ubuntu1+unity1
target: target-desktop-2 from Clean-2, live archive (setup.sh, logs/01-setup.txt), cold boot 2026-12-16 02:16:53 EET
reproduction: REPRODUCED
```

## 1. Reproduction and the lock paths

The session menu item "Switch Account…" ("Смена пользователя...") exists on one of the two lock screens only.

**Path 1: light-locker (the usual one on this stack).** light-locker owns org.gnome.ScreenSaver and
org.freedesktop.ScreenSaver (logs/03-menus.txt).
- `loginctl lock-session` shows light-locker's "session locked" screen (shots/a1-light-locker-lock.png).
- Then LightDM's greeter on VT 8 (shots/a2-greeter-vt8.png). On target2 that greeter is lightdm-gtk-greeter:
  `/etc/lightdm/lightdm.conf` sets `greeter-session=lightdm-greeter`, which points to lightdm-gtk-greeter
  (logs/14-greeter-config.txt; corrected after DC round 1, which caught it).
- Its power menu offers suspend, hibernate, restart and shut down, and no "Switch Account" (shots/a3-greeter-power-menu.png).
- Switching user there means picking another user in the greeter's own user list.
- This menu belongs to the greeter, run by the lightdm user, not to mike's indicator-session-service.

**Path 2: Unity's own lock screen.** It is used when light-locker is not the screensaver. To reproduce, light-locker was
ended with SIGTERM, which made compiz the owner of org.gnome.ScreenSaver (logs/04-unity-lock.txt), then
`loginctl lock-session 6` was run.
- Unity's lock screen came up on VT 7 (shots/b1-unity-lockscreen.png).
- The session menu of its panel shows "Смена пользователя...", "Mike" and "Ждущий режим" (shots/b2-unity-lockscreen-session-menu.png).
- A click on "Смена пользователя..." changes nothing: VT 7 stays, no greeter starts and no new LightDM session appears
  (shots/b3-after-switch-click.png, logs/05-switch-click.txt). The journal has:
  `indicator-sessi[2261]: my_switch_to_greeter: assertion 'p->dm_seat != NULL' failed`

**Which instances serve the menu** (logs/03-menus.txt, logs/06-panel-instances.txt):
- The lock screen panel's backend is `unity-panel-service --lockscreen-mode`, unity-panel-service-lockscreen.service.
- The menu comes from the single indicator-session-service of the user, pid 2261 (indicator-session.service). It
  exports the `desktop_lockscreen` profile, whose first item is `indicator.switch-to-greeter`. The normal panel uses the
  `desktop` profile of the same process, where the item is "Lock" (one user on the machine).
- `switch-to-greeter` is reported enabled. `can_switch` is `seat_allows_activation`, initialised TRUE and only updated
  from the login1 seat proxy, which is missing too (section 2).

**The normal panel (C's scope question).** The unlocked panel's session menu is served by the same process (`desktop`
profile). With one user on the machine it offers only "Lock", so the test needed a second user: t003u2 "Test Two" was
created on target2. Then, in a fresh session after `systemctl restart lightdm` with light-locker running
(logs/10-menus-two-users.txt, shots/d1-normal-panel-menu-two-users.png):
- the menu shows "Блокировка/смена пользователя..." (`switch-to-screensaver`), then "Mike" and "Test Two"
  (`switch-to-user`). Mike carries no logged-in marker: `logged-in-users []`, `active-user ''`;
- **a click on "Test Two" does nothing**: VT 7 stays, and the journal has
  `my_switch_to_username: assertion 'p->dm_seat != NULL' failed` (logs/11-normal-panel-switch-to-user.txt,
  shots/d2-after-test-two-click.png);
- **"Lock/Switch Account" works.** It locks through light-locker, and LightDM's greeter on VT 8 lets the user pick
  Test Two (logs/12-normal-panel-lock-switch.txt, shots/d3-lock-switch-greeter.png).

So the defect covers every direct switch from either menu (to the greeter, to a user, to the guest) and the user list's
session state. Only the lock path through light-locker works.

## 2. Root cause

- indicator-session-service is a systemd user unit (`PartOf=graphical-session.target`), so its environment is the user
  manager's.
- `/etc/X11/Xsession.d/95dbus_update-activation-env` (dbus) exports the session environment to the user manager with
  `dbus-update-activation-environment --systemd --all`. Beforehand it deliberately unsets the login-session specifics:
  XDG_SEAT, XDG_SEAT_PATH, XDG_SESSION_ID, XDG_SESSION_PATH, XDG_VTNR.
- logs/02-env.txt: unity-session (the session process LightDM started) has
  `XDG_SEAT=seat0 XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 XDG_SESSION_ID=6`. The user manager has none of
  them, and neither do indicator-session-service, unity-panel-service, compiz or light-locker.
- indicator-session finds its seats only through these variables (src/backend-dbus/utils.c):
  - the LightDM seat proxy (`dm_seat`) from XDG_SEAT_PATH;
  - the login1 seat proxy from XDG_SEAT.
  Without them both are NULL. `my_switch_to_greeter`, `my_switch_to_guest` and `my_switch_to_user` (actions.c) begin
  with `g_return_if_fail (p->dm_seat != NULL)`, so every switch from the menu is dropped with that warning.
- The same loss also empties the user list's session data. users.c and guest.c match logind's sessions against XDG_SEAT
  and XDG_SESSION_ID, and logs/03-menus.txt shows `switch-to-user` with `active-user ''` and `logged-in-users []`.

The variables are not lost by accident: the user manager is shared by every session of the user, so a session-specific
value in it would be wrong for the others. The information is available without them (logs/07-dm-api.txt):
- logind: `loginctl show-user mike -p Display` gives the user's graphical session (6), and that session has
  `Seat=seat0`.
- LightDM: `/org/freedesktop/DisplayManager` lists Sessions; Session0 has `UserName='mike'` and
  `Seat='/org/freedesktop/DisplayManager/Seat0'`.

## 3. Fix and target test

**The change** (indicator-session branch b/UNITY-20261214-003, option A of DESIGN.md, DC round 2 APPROVE):
- 902fa20: `src/backend-dbus/utils.c`, `utils.h`, `users.c`, `guest.c`. When neither XDG_SEAT nor XDG_SESSION_ID is set,
  the service reads logind's `session/auto`.
  - It takes the session's id and seat only if the session is of class `user` and belongs to its own uid.
  - With a seat, and with XDG_SEAT_PATH unset, it then takes the LightDM seat of its own user name's LightDM sessions,
    if they are all on one seat.
  - users.c and guest.c use the result through two helpers.
  - Everything else stays NULL, as before; set variables are used as before.
- b445fca: the LightDM lookup runs only for a session with a seat (an ssh session has none).
- 21334a9: changelog, 17.3.20+21.10.20210613.1-0ubuntu5+unity2.

**Build** (build-unity2/, b445fca):
- sbuild in resolute: Status successful; no compiler warning in the four files.
- The package's unit tests are not built: upstream's CMakeLists.txt has `enable_testing ()` and
  `add_subdirectory (tests)` commented out.
- indicator-session_17.3.20+21.10.20210613.1-0ubuntu5+unity2_amd64.deb sha256
  9271f537ae52fcabc57c3e277fd966d5900374c48d8aca7378603642e10d4321.
- A first build of 21334a9 (deb 395eb24f…) was tested in logs/20-26 before b445fca. Those logs show the same results
  and are kept. The results below are for b445fca.

**Target:** target2 with the live stack of setup.sh, plus the deb installed with dpkg -i (logs/30: dpkg -V rc 0).
Second user t003u2 "Test Two" (test-only). Greeter: lightdm-gtk-greeter as configured, and unity-greeter for test 7.

| DESIGN test | result | evidence |
|---|---|---|
| 1. Unity lock screen, Switch Account, 5 runs | greeter on a new VT in 0.12-0.14 s every run; unlock fine; 0 indicator-session warnings | logs/38, shots/h4 |
| 2. Lock screen, Test Two | greeter with Test Two selected, 0.14 s; 0 warnings | logs/39, shots/h5 |
| 3. Normal panel, Test Two | the session locks and the greeter shows Test Two; logging in as Test Two worked | logs/36, shots/h2 |
| 4. Normal panel, Lock/Switch | unchanged: light-locker locks, greeter on VT 8 | logs/35, shots/h1 |
| 5. User list | `active-user 'mike'`, `logged-in-users ['mike']`, with Test Two logged in `['t003u2','mike']` in both users' instances; ticks on both users in the menus; Mike → Test Two → Mike switches | logs/31, 37, shots/f1, h3 |
| 6. Seat proxies | the service subscribes to `/org/freedesktop/login1/seat/seat0` and `/org/freedesktop/DisplayManager/Seat0` (system bus match rules) with no XDG_SEAT* in its environment | logs/31 |
| 7. Greeter instance (unity-greeter) | as before the change (logs/16b): 0 of 29 variables XDG_SEAT*, `active-user ''`, `logged-in-users []`; no seat match rules; 0 warnings | logs/40, shots/h6 |
| 8. Guest | `HasGuestAccount false`; no guest item in any menu | logs/13, shots/f1, h3 |
| 9. Variables set | with the three variables from the session process in a drop-in, the service uses them (3 present), same state and rules; drop-in removed afterwards | logs/33 |
| 10. Seatless | run by hand from an ssh shell (session 99, no seat) on a private session bus: no seat match rules, 0 warnings | logs/32 |
| 11. Crash and re-login | SIGSEGV: restarted (NRestarts 1), same state and seat rules; after `systemctl restart lightdm` the new service bound to the new session (61, 97, 126) every time | logs/34, 31 |

**Incident (invalid run, kept):** logs/26 has a run where the lock screen menu's third item was clicked. That item is
"Ждущий режим" (suspend), because the lock screen menu lists no current user. The guest slept for about 2 min and was
woken with a key, under the 5 min watchdog limit. The run was repeated with the right item.

**Test-state cleanup:** target2 is restored to Clean-2 at the end of the task. That removes the deb, t003u2, the
lightdm.conf greeter edit and every helper in ~/p1.

### 3.1 Counted runs repeated on a cold boot (C, after the accidental suspend)

**Why:** logs/30-40 ran in the boot of 02:16:53, the boot in which the guest was suspended for about 2 min (logs/26).
logs/27 shows no watchdog action afterwards:
- 0 watchdog lines;
- systemd-logind, journald and resolved with NRestarts 0 and no failure lines;
- the "Killing process" lines are all session-scope, gvfs and document-portal stops at session or greeter ends.

Every counted test was still repeated after a cold power cycle (boot 03:05:07, NTP synchronized, no resume in the
journal), on the same gated deb 9271f537…:

| DESIGN test | cold-boot result | evidence |
|---|---|---|
| 1. Lock screen, Switch Account | 5/5, greeter in 0.12-0.13 s, 0 warnings; plus 20/20 more in greeterloop (menu, then Switch Account, greeter on VT 9) | logs/57, 63 |
| 2. Lock screen, Test Two | greeter with Test Two selected, 0 warnings (on the second attempt, see below) | logs/58, shots/k2 |
| 3. Normal panel, Test Two | the session locks and the greeter shows Test Two, 0 warnings | logs/55, shots/k1 |
| 4. Normal panel, Lock/Switch | unchanged: light-locker and greeter on VT 8 | logs/54 |
| 5. User list | both instances `logged-in-users ['t003u2','mike']`; Test Two → Mike switch, 0 warnings | logs/56 |
| 6. Seat proxies | login1 seat0 and LightDM Seat0 rules, no XDG_SEAT* | logs/50 |
| 7. Greeter instance (unity-greeter) | 0 of 29 variables, `active-user ''`, `[]`, no seat rules, 0 warnings | logs/64 |
| 9. Variables set | 3 present, used; off again: 0, lookup | logs/52 |
| 10. Seatless | no seat rules, 0 warnings | logs/51 |
| 11. Crash | SIGSEGV: NRestarts 1, same rules | logs/53 |

**One observation, not explained** (logs/59, shots/m1-m3):
- In the first attempt at test 2 on the cold boot, the session menu of Unity's lock screen panel did not open.
  - The indicator was highlighted but no popup appeared, on repeated clicks too, and arrow-key navigation stopped at
    the clock.
  - Other indicators' menus opened (sound).
- indicator-session took no action: no switch call, no LightDM log entry, 0 warnings. Its `desktop_lockscreen` menu
  was exported complete at that moment (logs/59).
- After an unlock and a new lock, the menu opened (shots/m4), and the test passed.
- It did not reproduce in 40 further locks:
  - logs/61: 20 locks, menu opened 20 of 20;
  - logs/63: 20 locks, each after a trip to the greeter (the sequence that preceded the failure), menu opened 20 of 20
    and switched 20 of 20.
- That is 1 failure in about 80 menu openings on this build. The cause is not known.
  - The failure is on the lock screen panel side (unity-panel-service `--lockscreen-mode`), which this change does not
    touch.
  - Ruled out: the greeter's org.bluez activation timeouts (logs/62), which happen on every greeter start, including
    in the passing runs.
  - Also ruled out, on C's two checks (logs/65):
    - **Harness.** The clicks were XTEST through xdotool on the existing pointer, not a fresh uinput device. The menu
      also stayed unopenable 20 s and more later.
    - **The new code path was idle** (wording corrected after Verifier round 2).
      - users.c kept re-listing sessions up to about the click: at 03:12:17, at 03:12:19, and at about 03:12:24-25.
      - The set of seat0 users and our own session's user did not change after the c8 removal at 03:12:09.06, so no
        rebuild followed.
      - The last possible user-section rebuild was at about 03:12:09.6, before the lock screen panel started at
        03:12:20.84. The click was at about 03:12:25.
      - This is an inference from the code and the journal; no D-Bus trace recorded it.
  - Recorded as an observation on the lock screen panel, not attributed to this change. Backlog: UNITY-20261216-001.
  - A's experience: about 120 lock-panel menu openings without this symptom. A's best guess for it is a failed XI2
    grab at popup time: GTK then leaves the item highlighted and shows no popup. Another client could still hold a
    grab right after a greeter trip, the VT switch back and Unity's shield regrab, with a 5 s-old panel service.
    A has a passive bpftrace script for XIGrabDevice in unity-panel-service and XGrabPointer/XGrabKeyboard in compiz,
    for UNITY-20261216-001. Verifier round 2 also lists ways to separate a menu-rebuild race from a panel race.

## 4. Publication and check on the live archive

Published 2026-12-16T05:12:39Z in snapshot unity-resolute-20261214-003 (gate `gate/release-gate.json`, source commit
`b445fca`). Checked on target2 from Clean-2 against the live archive (`gate/target-verification.txt`,
`gate/live-01-install.txt`, `gate/live-02-session.txt`, `gate/live-03..06-*.png`):

- the apt candidate and installed version is +unity2, and the deb's sha256 is the gated build's;
- after a cold boot, no XDG_SEAT* variables, both seat proxies present, and the user list is right;
- lock screen Switch Account brings up the greeter (0.69 s);
- lock screen Test Two brings up the greeter with Test Two selected (0.41 s);
- after logging in as Test Two, mike's instance shows logged-in-users ['t003u2', 'mike']; 0 warnings.

Two things on the way, neither in this change:

- The lock screen panel's session menu did not open on the first lock after the greeter trip of test 1, the same
  order as logs/59. That makes 2 of 2 in this order across two cold boots (UNITY-20261216-001).
- One Test Two run went to the greeter left over from test 1. LightDM did get "Switching to user t003u2", but it
  reused that existing greeter session, which still had Mike selected. The leftover was there because the test had
  returned from the greeter with `loginctl unlock-session` and `chvt 7`.

The package repository's default branch `unity/resolute` (github.com/Ubuntu-Unity-LifeSupport/indicator-session)
was fast-forwarded from `47aac89` to the published `b445fca` after `PUBLISHED`; `git ls-remote` shows
`b445fca2e6bb028ed6ec01941c2085886532aecc refs/heads/unity/resolute`.
