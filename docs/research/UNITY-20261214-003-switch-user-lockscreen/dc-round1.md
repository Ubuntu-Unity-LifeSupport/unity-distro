# Design Challenger, UNITY-20261214-003, round 1 (2026-12-16)

## VERDICT

```text
REVISE
```

Option A is the right layer, and I support it in principle. The evidence does not support B or C as the better choice. DESIGN.md does need fixing before coding starts. It makes two factual claims the sources contradict: that the greeter instance has XDG_SEAT_PATH, and that gnome-shell does the lookup synchronously. It also has gaps in scope (the normal panel, users.c and guest.c, the greeter instance), in the safety guards and in the test matrix. Nothing below argues for B.

Card fields affected: DESIGN "Options A" (lines 53-75), "B" cons (lines 83-86), "Facts for the lookup" (lines 40-49), "What A must not touch" (lines 92-96) and "Tests planned for A" (lines 98-111). The README "Root cause" section (lines 40-63) needs only the scope addition in finding 1.

## Evidence checked

- **Lost environment (holds).** logs/02-env.txt:6 shows the session process has XDG_SEAT, XDG_SEAT_PATH and XDG_SESSION_ID. Line 13 shows the user manager has none of them, and lines 7-8 show compiz and light-locker without them.
- **Failure (holds).** logs/05-switch-click.txt:6 has the `my_switch_to_greeter` assertion. logs/11:6 has `my_switch_to_username` on the normal panel.
- **Env-only lookup (holds).** utils.c:146 reads XDG_SEAT and utils.c:171 reads XDG_SEAT_PATH, with no fallback. users.c:373-374 and guest.c:112-113 read XDG_SEAT and XDG_SESSION_ID on every ListSessions reply.
- **The variables are sufficient (holds).** logs/08:3-7 shows the greeter on VT 8. logs/10:22, taken after the drop-in was removed (pid 6022), shows `active-user ''` again, so the cleanup worked. The "Permission denied" on logs/08:23 does not change that.
- **logind `session/auto` from user@.service (holds).** logs/09:1-4: the caller's cgroup is `app.slice/run-…service`, and the result is Id "6" on seat0. This matches logind's documented rule: the caller's own session if it has one, otherwise its user's display session.
- **LightDM Session object exists before the session runs (holds, timing fine).** In lightdm src/display-manager-service.c:411-423, `running_user_session_cb` registers `/org/freedesktop/DisplayManager/SessionN` and sets XDG_SEAT_PATH in the session's environment. src/seat.c:662-670 emits `RUNNING_USER_SESSION` before `session_run()`. So the object exists before unity-session runs, and therefore before graphical-session.target starts the unit.
- **Lifetime (holds).** The service is restarted for each login. run-systemd-session:12-17 stops any active graphical-session.target before starting the new one. logs/10 → logs/11 shows the service pid going 6022 → 7310 and the session going 6 → 31. The card does not record what happened in between (a re-login?). Please add one line saying so.

## Findings

1. **Scope: the normal panel and the user list, not only the lock screen.** This is the coordinator's addition 1.
   - The defect is one NULL `dm_seat` plus a NULL seat/session id. It hits these paths:
     - `my_switch_to_greeter`, `my_switch_to_guest` and `my_switch_to_username` (actions.c:981, 995, 1009);
     - users.c:541 (`activate_user`);
     - guest.c:244 (switch to guest);
     - `HasGuestAccount` tracking (guest.c:254-281);
     - the logged-in and active-user state (users.c:393-396, guest.c:132-142).
   - logs/10-12 confirm all of this on the normal panel: Test Two does nothing (logs/11:6), there is no logged-in marker on Mike (logs/10:22), and Lock/Switch works through light-locker plus the greeter (logs/12:2).
   - Option A as designed already covers every one of these paths, because they all read the same proxies and the same helper. Changing B to the same scope would not alter the comparison.
   - **Required:** README section 1 and the DESIGN problem statement should name the normal-panel direct switch and the user-list state as part of the defect. The title should stop saying "lock screen" only.

2. **Factual error: the greeter instance has no XDG_SEAT_PATH, and A changes it unless guarded.** DESIGN.md:67-69 says "the greeter instance runs as lightdm with XDG_SEAT_PATH set by LightDM". The sources say otherwise:
   - LightDM sets XDG_SEAT_PATH only for user sessions: `RUNNING_USER_SESSION` is emitted only `if (!IS_GREETER_SESSION (session))` (lightdm src/seat.c:662-667, src/display-manager-service.c:417). Greeters get only XDG_SEAT (src/seat-local.c:237).
   - unity-greeter does not run indicator-session in its own environment. It runs `systemctl --user start … indicator-session …` (packages/unity-greeter/src/unity-greeter.vala:645), so the greeter's instance is a unit of the lightdm user's manager. That manager is the `manager-early` session 25 in logs/08:10 and session 36 in logs/12:6.
   - Consequence under A, for the lightdm user's instance:
     - The LightDM UserName match finds nothing, because greeters are not in `Sessions`. dm_seat stays NULL, as today.
     - But logind `session/auto` for uid 109 would resolve to the greeter session (c3/c4), provided systemd counts a greeter-class session as the user's display session. The instance would then gain a login1 seat0 proxy, a session id and seat0 session tracking that it never had. That is a behaviour change in the greeter.
   - The "upstream 4168038 behaviour" that DESIGN.md:69 cites is not in our checkout (150 commits on unity/resolute). The card must give the repository and quote the commit, or drop the reference.
   - **Required:**
     - (a) Correct the claim.
     - (b) Apply the fallback only when the `session/auto` session's `Class` is `user`. A greeter instance then stays exactly as today.
     - (c) Add a test: with unity-greeter as the greeter, the greeter's indicator-session-service environment and menu are unchanged.

3. **Greeter discrepancy in the card itself.** README line 18 and screenshot a2 say unity-greeter. But logs/08:19-20 and logs/12:11 show `/usr/sbin/lightdm-gtk-greeter` as the greeter started by both SwitchToGreeter and the light-locker lock.
   - **Required:** record which greeter target2's LightDM configuration selects, and correct README section 1. This matters for finding 2: lightdm-gtk-greeter does not start indicator-session through `systemctl --user`, so the greeter-instance test must run with unity-greeter, the default for Ubuntu Unity.

4. **The gnome-shell precedent is misquoted, and the lookup should be asynchronous.**
   - DESIGN.md:56 says "synchronously at start-up, the way gnome-shell does". gnome-shell's js/misc/loginManager.js (current main) calls `SystemdLoginSession.newAsync(... '/org/freedesktop/login1/session/auto')` and reads only `Id`. That is asynchronous, with no greeter special case.
   - The existing structure already supports async chaining:
     - utils.c:41-75 runs `callback` when `pending` reaches 0;
     - a lookup step can do `pending++`, and its completion can start the seat-proxy creation (another `pending++`) before decrementing its own count.
   - `on_proxies_ready` (backend-dbus.c:33-63) then runs only after the ids are known. users.c and guest.c can never read the helper before it is set, because they call ListSessions only after `set_proxies`.
   - A synchronous call blocks the main loop for up to 25 s if logind hangs, and it ignores `data->cancellable`.
   - **Required:**
     - either make both lookups async steps in the pending counter, passing `data->cancellable`;
     - or justify the synchronous call with a bounded timeout.
   - Correct the precedent text either way.

5. **Seatless and odd results from logind.**
   - `session/auto` can resolve to a session with `Seat = ("", "/")`. That happens when the service is started outside the unit, for example by hand from an ssh shell: logs/09:6 shows session 28 there.
   - Today's code would then build `/org/freedesktop/login1/seat/` (utils.c:150).
   - **Required:**
     - If the seat id is empty, create no login1 seat proxy and set no seat id.
     - If the `session/auto` call fails, behave exactly as today (all NULL), with a `g_debug` rather than a `g_warning`, because systems without logind are expected.

6. **Security: the lookup must stay within the caller's own uid and user.** This is the coordinator's addition 2.
   - **logind.** `session/auto` is resolved by logind from the D-Bus sender's credentials: the caller's own session, otherwise the display session of the caller's uid. A process of uid 1000 cannot get another uid's session this way.
     - Defence in depth (cheap, recommended): also read the session's `User` property, which is `(uo)`, and accept it only if the uid equals `getuid()` and `Class` is `user` (see finding 2). Otherwise fall back to NULL.
   - **LightDM.**
     - `g_get_user_name()` resolves through the passwd entry for `getuid()`. GLib honours `$LOGNAME` only if that entry's uid equals `getuid()`, so the name is tied to the uid.
     - LightDM's `UserName` is the authenticated user of the session.
     - Exact string match. For aliases that share a uid, a mismatch gives NULL, which fails closed.
     - The rule must be: take every `Session` whose `UserName` equals that name; if all of them name one `Seat`, use it; if they name none or several different seats, use NULL plus a `g_warning`. DESIGN.md:62-65 says this; keep it.
     - Seat paths must come only from LightDM's own `Seat` property. Never build one from a name; DESIGN.md:65 already says so.
   - **Can a failure act on another user's seat?** Only a seat on which the caller itself has a LightDM session can be chosen. Every failure ends in NULL, and NULL ends at the same `g_return_if_fail` guards as today (actions.c:981, 995, 1009; users.c:541; guest.c:244). No path picks a "first" or default seat.
     - **Required:** state this as an invariant in DESIGN, and add a code-review check that no fallback chooses a seat from `Seats[0]` or similar.

7. **The guest path will change behaviour. The design should say so instead of promising it won't.**
   - The coordinator asks that switch-to-guest and guest.c not change. Literally that cannot hold, because guest.c's state comes from the same proxies:
     - with a non-NULL `dm_seat`, guest.c:275-281 starts tracking `HasGuestAccount`, so on a LightDM with a guest account the "Guest Session" item can appear where it never did;
     - guest.c:132-142 will now compute logged-in and active guest from seat0 sessions;
     - `my_switch_to_guest` (actions.c:995 and guest.c:244) goes from a silent no-op to an actual LightDM `SwitchToGuest` call.
   - These are the original, intended behaviours restored. A adds no guest-specific logic.
   - **Required:**
     - State in DESIGN that guest.c's only change is replacing `g_getenv` with the helper (guest.c:112-113), and that guest behaviour returns to upstream's design when LightDM offers a guest account.
     - Record target2's `HasGuestAccount` value (expected false on 26.04's LightDM configuration) in the tests, so "no guest item appears" is shown, not assumed.

8. **The patch scope statement is incomplete.**
   - DESIGN.md:55 says only `utils.c` changes. The design itself needs:
     - users.c:373-374 and guest.c:112-113 to call the helper;
     - the helper declared in `utils.h`.
   - The minimal patch is these four files and nothing else: no unit-file change (data/indicator-session.service.in is untouched) and no new D-Bus API.
   - The package uses source format 1.0 (debian/source/format) with no debian/patches, so the change goes directly into the tree, as +unity1 did.
   - **Required:** list the four files explicitly.

9. **Untouchables (confirmed clean).** I found nothing in A that touches unity's lockscreen/, data/unity7.service.in, the unity-lock-guard files or units, unity-panel-service-lockscreen.service, LightDM or dbus. Option A is confined to indicator-session's src/backend-dbus/. Keep the DESIGN.md:92-96 statement, and widen it so it also names unity-greeter (no change) and unity-session (no change under A).

10. **B is weighed unfairly on the second-session case.**
    - DESIGN.md:84-86 counts "a second graphical session of the same user would overwrite them" against B only. Under A the same case is no better:
      - run-systemd-session:12-17 restarts graphical-session.target for the second session;
      - the restarted service's `session/auto` gives logind's display session;
      - logind keeps the first graphical session as the display session until it ends, so A binds to the first session, not the one that restarted it.
    - Neither option can be right for both sessions, because the service is one instance per user manager. This is a limitation of the whole stack, and LightDM won't start two sessions of the same user on one seat anyway. Say so for both options rather than as a B con.
    - The real reasons against B:
      - it couples unity-session to indicator-session's unit name;
      - it reintroduces values specific to one session into the user manager's unit configuration;
      - it needs cleanup at the end of the session;
      - it leaves the defect for any other launcher. unity-greeter (finding 2) is one, though there it would not apply anyway.
    - B is smaller, but A is where the wrong assumption lives. A stands.

11. **Test plan.** The matrix is not adequate yet. Changes needed:
    - **Test 3 cannot pass as written.** `seat_allows_activation` starts as TRUE (actions.c:1122) and is updated only on `notify::can-multi-session` (actions.c:148-160, 178-179). Nothing reads the value when the proxy is set, so "can_switch follows the login1 seat" cannot be observed on seat0, where CanMultiSession is TRUE. Reword it as: the login1 seat proxy exists (bpftrace or a debug line) and `logged-in-users` and `active-user` are correct. Or state explicitly that the initial-value gap is a separate upstream behaviour outside this task.
    - **Add the normal-panel cases from finding 1,** with the two-user setup:
      - (a) the `logged-in-users` marker is on Mike (redo the d1 view);
      - (b) clicking "Test Two" opens the greeter with Test Two preselected, after a PromptLock;
      - (c) Lock/Switch is unchanged (redo logs/12).
    - **Add the greeter-instance test** from finding 2(c), with unity-greeter.
    - **Add a no-guest-item check** with `HasGuestAccount` recorded (finding 7).
    - **Add a seatless case** (finding 5): run the patched binary by hand from an ssh shell with the variables unset and a different bus name, or a unit-free check through `env -u`. Expected: no seat proxy, no warning flood. If that is not practical, state it as reasoning, the same way test 6 does.
    - **Keep test 5** (variables set → env path unchanged). The existing unit tests already cover the env path: tests/backend-dbus/gtest-mock-dbus-fixture.h:63-67 sets XDG_SEAT_PATH and XDG_SEAT, and mock-login1-seat.cc:188 sets XDG_SESSION_ID. They must pass in the build (debian/rules:14-15). A new mock test for the fallback is optional, but it would be the only automated cover for it.
    - **Test 7 (SIGSEGV restart).** Also check that the restarted service's lookup gives the current display session after a re-login (the 6 → 31 case in logs/10-11).

## Summary for the owner

Keep A. Before coding:
- fix the greeter claim and the gnome-shell claim (findings 2, 4);
- record which greeter target2 uses (finding 3);
- add the `Class=user` and `uid == getuid()` guards, seatless handling and the fail-closed invariant (findings 2, 5, 6);
- widen the scope statement to the normal panel and the four files (findings 1, 8);
- restate the guest and second-session effects honestly (findings 7, 10);
- update the test matrix (finding 11).

Then request round 2.
