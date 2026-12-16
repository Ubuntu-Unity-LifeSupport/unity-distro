# UNITY-20261214-003: design options

Revised after DC round 1 (dc-round1.md: REVISE). Changes are marked "(DC 1.n)", where n is the finding.
DC round 2 (dc-round2.md): **APPROVE**, with conditions C1-C3. They are recorded below, marked "(DC 2 Cn)".

## The problem

indicator-session-service runs as a systemd user unit. It finds its seat and session only from XDG_SEAT, XDG_SEAT_PATH and
XDG_SESSION_ID, which dbus deliberately keeps out of the user manager (README section 2). The same process serves the
unlocked panel's menu (`desktop` profile) and Unity's lock screen menu (`desktop_lockscreen`). (DC 1.1) Effects:
- **The LightDM seat proxy (`dm_seat`) is NULL.** Every direct switch from either menu is dropped at
  `g_return_if_fail (p->dm_seat != NULL)`:
  - Switch Account on the lock screen (`my_switch_to_greeter`, logs/05);
  - a user item in the normal or lock screen menu (`my_switch_to_username`, logs/11);
  - Guest Session (`my_switch_to_guest`).
  LightDM's `HasGuestAccount` is never tracked either (guest.c:254-281).
- **The login1 seat proxy is NULL.** `CanMultiSession` and `CanGraphical` are never observed.
- **users.c and guest.c skip every logind session,** because none matches a NULL XDG_SEAT. `active-user` is `''`,
  `logged-in-users` is `[]`, and no user has the logged-in marker (logs/10, shots/d1).
- **What still works:** "Lock/Switch Account" (logs/12). It locks through light-locker, and LightDM's greeter lets the
  user pick another account.

Sufficiency (logs/08): the three variables given to the unit by a temporary runtime drop-in are enough.
- `active-user 'mike'` and `logged-in-users ['mike']`.
- Switch Account on Unity's lock screen opened LightDM's greeter on VT 8.

## Existing fixes (subagent search 2026-12-16)

- **Known, not fixed anywhere.**
  - LP #2076128 "Cannot switch users" (24.04), with this exact assertion; a 2026-10-16 comment reports it on Ubuntu
    Unity 26.04.
  - LP #1831491 against dbus, "Do not unset XDG_SEAT & XDG_SESSION_ID in 95dbus_update-activation-env (Unity7)",
    open since 2019.
  - LP #1936736 (20.04), the same assertion, cause not analysed.
- **Why dbus unsets them.**
  - 634e1e74 (2015, user-bus patch set, fd.o #61301) unset XDG_SEAT, XDG_SESSION_ID and XDG_VTNR.
  - db9c0253 (2023-09-01, dbus 1.14.10-3, in noble) added XDG_SEAT_PATH and XDG_SESSION_PATH, "specific to a single
    login session".
- **Newer versions.**
  - Ubuntu: 17.3.20+21.10.20210613.1-0ubuntu5 is the newest.
  - Upstream lp:indicator-session's last release is 2021-06-13.
  - The Ayatana fork, https://github.com/AyatanaIndicators/ayatana-indicator-session HEAD 69c8211 of 2026-11-19, has
    the same env-only lookup.
  - Outcome: NOT_FIXED.
- **Precedent.** gnome-shell's `js/misc/loginManager.js` handles the same unset asynchronously. Without XDG_SESSION_ID
  it creates a proxy for logind's `/org/freedesktop/login1/session/auto` (`newAsync`) and reads its `Id`. (DC 1.4)

## Facts for the lookup

- **logind `session/auto`.** logind resolves it from the D-Bus caller's credentials: the caller's own session, otherwise
  the display session of the caller's uid.
  - From mike's user manager (logs/09): `Id "6"`, `Seat seat0`.
  - From an ssh shell it is the shell's own session (28), with no seat.
  - From the lightdm user's manager while a greeter runs (logs/15, logs/16): the greeter session (`c5`, `c6`), with
    `Class "greeter"`, `Seat seat0` and `User 109`. (DC 1.2)
- **LightDM.** `/org/freedesktop/DisplayManager` property `Sessions` lists user sessions only.
  - Session0 has `UserName 'mike'` and `Seat '/org/freedesktop/DisplayManager/Seat0'` (logs/07).
  - Greeter sessions are not listed. LightDM registers a user session's object before running the session
    (lightdm src/seat.c:662-670, src/display-manager-service.c:411-423), so the object exists before
    graphical-session.target starts the unit.
  - The objects carry no logind ids; the only mapping is the user name to Session.Seat.
- **The greeter on target2.** (DC 1.3, logs/14)
  - `/etc/lightdm/lightdm.conf` sets `greeter-session=lightdm-greeter`, and that alternative points to
    lightdm-gtk-greeter. So the greeter seen in README section 1 and in shots/a2, a3, c1 and d3 is
    lightdm-gtk-greeter, which runs no indicator-session.
  - unity-greeter (`/usr/share/lightdm/lightdm.conf.d/50-unity-greeter.conf`, overridden by `/etc`) starts
    indicator-session as `indicator-session.service` in the lightdm user's manager (logs/16).
  - Its environment, read as root (logs/16b; logs/16's read had failed, DC 2 C3), has 29 variables and no
    XDG_SEAT*.
  - Its actions show `active-user ''` and `logged-in-users []`.
  - For the greeter-instance tests, target2 was switched to unity-greeter by editing `/etc/lightdm/lightdm.conf`. This
    is test state, undone by the Clean-2 restore.

## Options

### A. indicator-session finds its seat and session when the variables are missing (chosen)

**Files (DC 1.8).** Exactly four, edited directly in the tree (source format 1.0, as +unity1 was):
- `src/backend-dbus/utils.c`, `src/backend-dbus/utils.h`;
- `src/backend-dbus/users.c`, `src/backend-dbus/guest.c` (only `g_getenv ("XDG_SEAT")` and `g_getenv ("XDG_SESSION_ID")`
  replaced by the helper).
- No unit file, no new D-Bus API, no change to actions.c or service.c.

**Lookup, inside `indicator_session_util_get_session_proxies` (DC 1.4).** Asynchronous, as extra steps of the existing
`pending` counter, using `data->cancellable`:
1. **Variables set (DC 2 C2).** XDG_SEAT and XDG_SESSION_ID form a pair. If either is set, the environment is used for
   both exactly as today and logind is not asked. XDG_SEAT_PATH is independent: if set, it is used as today.
2. **Otherwise, logind.** Get `session/auto`'s `Id`, `Class`, `User` and `Seat` (one async proxy or GetAll). Accept the
   result only if both hold:
   - `Class` is `user` (DC 1.2): a greeter instance keeps exactly today's behaviour;
   - `User`'s uid equals `getuid()` (DC 1.6).
   Then:
   - the session id becomes the helper's current session id;
   - a non-empty seat id becomes the helper's current seat id and starts the login1 seat proxy (DC 1.5).
   An empty seat id, a failed call, or a rejected result leaves both NULL, as today, with a `g_debug`.
3. **LightDM, only if XDG_SEAT_PATH is unset and step 2 accepted a session with a seat** (class `user`, own uid,
   non-empty seat; DC 2 C1, and a seatless session such as ssh has no display manager seat, implementation commit b445fca). If the
   pair came from the environment, or logind failed or was rejected, dm_seat stays NULL as today. So the greeter
   instance (class `greeter`) never asks LightDM. Get `Sessions` from `/org/freedesktop/DisplayManager`, then
   `UserName` and `Seat` of each.
   - Keep only the sessions whose `UserName` equals `g_get_user_name ()`.
   - If they all name one seat, create `dm_seat` for that path.
   - If they name none, nothing is created (a `g_debug`).
   - If they name several different seats, nothing is created and a `g_warning` is logged.
   - Failure leaves `dm_seat` NULL, as today.
4. **Ordering.** `pending` reaches 0 only after the lookups and the proxies they start. So `on_proxies_ready`
   (backend-dbus.c) and the first ListSessions in users.c and guest.c see the final ids. The helper
   (`indicator_session_util_get_current_seat_id ()`, `…_session_id ()`) returns the variable if set, else the
   looked-up value, else NULL.

**Invariant (DC 1.6).** The fallback can choose only:
- the caller's own logind user session: logind resolves `auto` from the caller's credentials, and the result is
  checked for the own uid and class `user`;
- a LightDM seat on which the caller's own user name has a session.

Every failure or ambiguity ends in NULL. NULL hits the same guards as today: actions.c:981, 995, 1009; users.c:541;
guest.c:244. No code path picks a first or default seat (`Seats[0]`, `Seat0`, `seat0`) or builds a path from a name.
The code review checks this.

**Guest (DC 1.7).** guest.c's only edit is the helper in place of `g_getenv` (guest.c:112-113). Guest behaviour then
returns to upstream's design:
- the Guest Session item appears only if LightDM's seat reports `HasGuestAccount`;
- switch-to-guest calls LightDM;
- the guest's logged-in and active state is computed.
On target2 guest is not enabled: Seat0 `HasGuestAccount false`, no guest-account script, logs/13. So no guest item
appears, and the tests record that.

**Second graphical session of the same user (DC 1.10).** This is a limit of the stack, not of A or B.
- The service is one instance per user manager. run-systemd-session restarts graphical-session.target for each
  session.
- Under A the restarted service binds to logind's display session, which stays the first graphical session while it
  lasts. Under B it would bind to the last session started.
- Neither is right for both sessions. LightDM does not start two sessions of one user on one seat.

- **Pros.** It fixes the component that makes the wrong assumption, for every desktop that runs it under systemd --user.
  It keeps dbus's per-session rule and follows gnome-shell's lookup. It is a candidate answer to LP #2076128 (only
  with May's decision).
- **Cons.** A C patch in a package we already carry (+unity1). Two more async lookups at start-up.

### B. unity-session gives indicator-session.service the session's variables

`run-systemd-session` writes a runtime drop-in `indicator-session.service.d/` with the session's
`XDG_SEAT/XDG_SEAT_PATH/XDG_SESSION_ID` before starting the session target. This is the test drop-in of logs/08.
- **Pros.** A few lines.
- **Cons (DC 1.10).**
  - It couples unity-session to indicator-session's unit name.
  - It puts one session's values into the user manager's unit configuration, against dbus's rule, and needs cleanup
    at session end.
  - It leaves the defect in indicator-session for every other launcher.

### C. Re-export the variables to the whole user manager

Rejected: it reverses dbus's decision for every unit (db9c0253, fd.o #61301).

## What A must not touch (DC 1.9)

- unity's lockscreen/, data/unity7.service.in, the unity-lock-guard files and units, unity-panel-service-lockscreen.service;
- unity-greeter, unity-session, LightDM and dbus.

A is confined to indicator-session's src/backend-dbus/. The lock screen panel only shows the menu that the service
exports.

## Tests planned for A (target2, live stack plus the gated indicator-session)

The setup is two users: mike and t003u2 "Test Two", test-only, removed by the Clean-2 restore. Both greeters are run:
lightdm-gtk-greeter as configured, and unity-greeter where stated.

1. **Lock screen, Switch Account.** Unity's own lock screen (light-locker ended), then Switch Account: the greeter on
   VT 8 within a few seconds; unlock afterwards. 5 runs.
2. **Lock screen, Test Two.** Pick Test Two from the lock screen's menu: the greeter with Test Two selected.
3. **Normal panel, Test Two** (DC 1.11). Pick Test Two from the unlocked menu: the session locks (`PromptLock`, LightDM
   locks it) and the greeter shows Test Two.
4. **Normal panel, Lock/Switch** unchanged (repeat logs/12).
5. **User list state.** `active-user 'mike'`, `logged-in-users ['mike']`, and the logged-in marker on Mike in both menus
   (screenshots). With Test Two logged in as well, both are marked.
6. **Login1 seat proxy** (DC 1.11, replaces "can_switch follows the seat"). The proxy exists: logind's
   `org.freedesktop.login1` seat0 match rules or a bpftrace on the proxy constructor. `seat_allows_activation` is
   initialised TRUE and only updated on change (actions.c:148-160, 1122). That initial-value gap is upstream behaviour
   outside this task, and is recorded, not changed.
7. **Greeter instance unchanged** (DC 1.2, 1.3). With unity-greeter, its indicator-session-service:
   - has the same environment, and its actions show the same state as before (logs/16);
   - creates no login1 seat proxy (session/auto is class `greeter`, rejected) and no dm_seat (the LightDM step runs only
     after an accepted logind session; DC 2 C1);
   - the baseline environment is read as root (logs/16b, DC 2 C3);
   - the greeter's menu is unchanged (screenshot).
8. **Guest.** `HasGuestAccount false` recorded; no guest item in any menu.
9. **Variables set.** The service started with the variables (the drop-in of logs/08) uses them. The build's own unit
   tests cover the env path (tests/backend-dbus mock fixture sets XDG_SEAT_PATH, XDG_SEAT and XDG_SESSION_ID) and must
   pass.
10. **Seatless.** The patched binary run by hand from an ssh shell (session 28, no seat), with the variables unset and
    under a different bus name if practical. Expected: no login1 seat proxy, no warning flood. Otherwise stated as
    reasoning.
11. **Crash and re-login.**
    - SIGSEGV of indicator-session-service: it restarts and the lookup runs again.
    - After a re-login (`systemctl restart lightdm`), the new service binds to the new display session (as 6 → 31 in
      logs/10 → logs/11, where the restart in between was `systemctl restart lightdm`).
