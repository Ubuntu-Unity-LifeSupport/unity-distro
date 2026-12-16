# UNITY-20261214-003: design options

## The problem

indicator-session-service runs as a systemd user unit. It finds its seat and session only from XDG_SEAT, XDG_SEAT_PATH and
XDG_SESSION_ID, which dbus deliberately keeps out of the user manager (README section 2). As a result:
- the LightDM seat proxy is NULL, so Switch Account, Guest Session and switching to another user from the menu do
  nothing (assertion `p->dm_seat != NULL`);
- the login1 seat proxy is NULL, so `CanMultiSession` and `CanGraphical` never update `can_switch` (it stays TRUE);
- users.c and guest.c skip every logind session, because none matches a NULL XDG_SEAT. `active-user` is empty,
  `logged-in-users` is `[]`, and the guest's `is-logged-in`/`is-active` are always false.

Sufficiency (logs/08-sufficiency.txt): the three variables given to the unit by a temporary runtime drop-in are enough.
- `switch-to-user` shows `active-user 'mike'` and `logged-in-users ['mike']`.
- A click on "Switch Account" on Unity's lock screen opened LightDM's greeter on VT 8 (new greeter session c3), and
  the session unlocked normally afterwards.

## Existing fixes (subagent search 2026-12-16)

- **Known, not fixed anywhere.**
  - LP #2076128 "Cannot switch users", 24.04, with this exact assertion; a 2026-10-16 comment reports it on Ubuntu
    Unity 26.04. Confirmed, no analysis.
  - LP #1831491 against dbus, "Do not unset XDG_SEAT & XDG_SESSION_ID in 95dbus_update-activation-env (Unity7)",
    open since 2019.
  - LP #1936736 (20.04), the same assertion, cause not analysed.
- **Why dbus unsets them.**
  - 634e1e74 (2015, user-bus patch set, fd.o #61301) unset XDG_SEAT, XDG_SESSION_ID and XDG_VTNR.
  - db9c0253 (2023-09-01, dbus 1.14.10-3, in noble) added XDG_SEAT_PATH and XDG_SESSION_PATH, "specific to a single
    login session".
  - So the login1 seat lookup has been broken under systemd since 2015, and the LightDM seat since noble, which
    matches when LP #2076128 was filed.
- **Newer versions.** 17.3.20+21.10.20210613.1-0ubuntu5 is the newest in Ubuntu (resolute and later series).
  - Upstream lp:indicator-session's last release is 2021-06-13.
  - The Ayatana fork, HEAD 69c8211 of 2026-11-19, has the same env-only lookup (no fallback since 2013). It avoids the
    bug only where it is started from XDG autostart.
  - Outcome: NOT_FIXED.
- **Precedent for the lookup.** gnome-shell's `loginManager.js` handles the same unset: without XDG_SESSION_ID it reads
  logind's `/org/freedesktop/login1/session/auto` and its `Id` and `Seat`.

## Facts for the lookup

- logs/09-login1-auto.txt: from a user-manager service (`systemd-run --user`, cgroup `app.slice`), logind's
  `session/auto` resolves to the user's display session: `Id "6"`, `Seat ("seat0", ...)`. `User.Display` is session 6
  too. From an ssh shell, `auto` is the shell's own session (28), which is why a service must not run inside one.
- logs/07-dm-api.txt: LightDM's `/org/freedesktop/DisplayManager` property `Sessions` lists Session0 with
  `UserName 'mike'` and `Seat '/org/freedesktop/DisplayManager/Seat0'`.
  - LightDM's objects carry no logind ids. The only mapping is the user name to Session.Seat. It is ambiguous only if
    the same user has LightDM sessions on two LightDM seats at once.
  - The bus policy lets any user read these properties.

## Options

### A. indicator-session finds its seat and session when the variables are missing (chosen)

In `src/backend-dbus/utils.c` (`indicator_session_util_get_session_proxies`), only when a variable is unset:
1. **XDG_SEAT / XDG_SESSION_ID.** Read logind `session/auto` (`Id`, `Seat`) once, synchronously at start-up, the way
   gnome-shell does. Use the results where the code now uses the variables:
   - the login1 seat proxy path;
   - users.c and guest.c's `current_seat_id` and `current_session_id`.
   This goes through one small helper that returns the variable if set, else the looked-up value, cached.
2. **XDG_SEAT_PATH.** Read LightDM's `Sessions`, keep those whose `UserName` is the current user (`g_get_user_name`),
   and take their `Seat`.
   - If they all name one seat, use it.
   - Several different seats: none is chosen, as today, with a g_warning.
   - Seat paths come only from LightDM; nothing is built from a name.

When the variables are set (XDG autostart, the greeter's own instance, other desktops), nothing changes. The greeter
instance runs as lightdm with XDG_SEAT_PATH set by LightDM, and upstream's 4168038 behaviour for a greeter without one
is kept.

- **Pros.** It fixes the component that makes the wrong assumption, for every desktop that runs it under systemd
  --user (Unity, and Lomiri for the Ayatana fork). It keeps dbus's per-session rule. It uses the same lookup
  gnome-shell uses, and it is a candidate for LP #2076128 (only with May's decision).
- **Cons.** A C patch to a package we carry already (+unity1). It adds one synchronous logind call at start-up, and
  one round of async calls to LightDM.

### B. unity-session gives indicator-session.service the session's variables

`run-systemd-session` runs inside the session process, which has the variables. It would write a runtime drop-in
`$XDG_RUNTIME_DIR/systemd/user/indicator-session.service.d/` with
`Environment=XDG_SEAT=… XDG_SEAT_PATH=… XDG_SESSION_ID=…` before starting the session target. This is the test drop-in
of logs/08.
- **Pros.** A few lines, in a package that already writes session-start state.
- **Cons.** It reintroduces exactly what dbus removed, scoped to one unit. The values belong to one session, while the
  unit belongs to the user manager. A second graphical session of the same user, or a remote one, would overwrite
  them. It fixes only Unity and leaves the defect in indicator-session.

### C. Re-export the variables to the whole user manager

Rejected: it reverses dbus's decision for every unit (db9c0253, fd.o #61301).

## What A must not touch

- unity's lockscreen/, data/unity7.service.in, the lock-guard files and units, and the lockscreen panel unit: A
  changes none of them. The lock screen panel only shows the menu that indicator-session-service exports.
- LightDM and dbus are unchanged.

## Tests planned for A (target2, live stack plus the gated indicator-session)

0. **Scope matrix (C, after the normal-panel finding).**
   - Switch to Test Two from the normal panel's menu.
   - Switch to Test Two from the lock screen's menu.
   - Switch Account from Unity's lock screen.
   - The logged-in marker in the user list.
   - The guest item: guest sessions are not enabled on this stack (logs/13-guest-state.txt). LightDM Seat0 has
     `HasGuestAccount false` and no guest-account script is installed, so the menus show no guest item. The guest
     path is stated as reasoning: switch-to-guest uses the same dm_seat, and guest.c's session matching changes only
     by getting the seat and session ids.
1. **Repro scenario.** Unity's own lock screen with light-locker ended, then "Switch Account" opens the greeter on
   VT 8; then unlock. Run 5 times.
2. **light-locker path.** Lock with light-locker, unlock: unchanged; the greeter's menu is not affected.
3. **Menu state.** `switch-to-user` shows active-user and logged-in-users, and `can_switch` follows the login1 seat
   (CanMultiSession).
4. **Normal panel.** The desktop menu is unchanged for one user. With a second user created for the test, the
   "Lock/Switch Account" path and switching to that user from the menu work.
5. **Variables set.** If the service is started with the variables (the drop-in of logs/08), the env path is used
   unchanged.
6. **No LightDM session for the user.** A not-LightDM case cannot run on this VM; stated as reasoning: dm_seat stays
   NULL as today, and logind still gives seat and session.
7. **Crash and restart.** SIGSEGV of indicator-session-service: restarted, lookup again, Switch Account still works.
