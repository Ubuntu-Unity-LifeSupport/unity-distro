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
