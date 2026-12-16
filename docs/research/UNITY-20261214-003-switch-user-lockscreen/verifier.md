# Verifier, UNITY-20261214-003, round 1 (2026-12-16)

```text
verdict: PASS
finding: PATCH_CORRECT
review_status: REVIEWED
independent_reproduction_required: false (the owner's before/after live runs on target2 are adequate; I ran nothing on a VM)
```

I reviewed the supplied evidence and the code only. I operated no VM and built nothing.

## Checked directly

- **The gated deb.** Its sha256 is `9271f537…4d8aca7378603642e10d4321`, the same as the manifest and logs/30:2. It holds Version `…0ubuntu5+unity2`. Running `strings` on the unpacked `indicator-session-service` finds `/org/freedesktop/login1/session/auto`, `%s: %s has sessions on more than one display manager seat`, `%s: logind session %s is not a user session of ours`, `org.freedesktop.DisplayManager.Session` and `no display manager session of %s`. So the deb carries the new code.
- **The manifest** records `source_commit` b445fca, and `source_tree_hash` f5361d5 equals `git rev-parse b445fca^{tree}`.
- **The sbuild log** ends with `Status: successful`. It has 27 warning lines, and none is in utils.c, users.c or guest.c. The only compiler warning is a deprecation at actions.c:737, which this patch does not touch.
- **Version order.** `dpkg --compare-versions …+unity2 gt …+unity1` is true. Only `+unity1` is in `/srv/aptly/public/pool/main/i/indicator-session/`.

## Findings

1. **Root cause and reproduction are supported.**
   - logs/05:5 and logs/11:6 show the `dm_seat != NULL` assertions on the unmodified +unity1 build, for switch-to-greeter and switch-to-user.
   - logs/03 (end) shows `active-user ''` and `logged-in-users []`.
   - Sufficiency: logs/08:2-8 shows that putting the three variables into the service's environment makes the lock-screen click start greeter c3 on tty8.
   - logs/09 shows `session/auto` from a process outside any session resolving to session 6 on seat0.
   - Minor gap: no log reads the unmodified service's own environment. In logs/02 the `pgrep` calls fail on names longer than 15 characters, so the service line is missing. In logs/08:21 the read after the restart fails with Permission denied. That the service lacks the variables is still well supported indirectly: logs/02 shows the user manager has none of them, the unit file sets no Environment, and the drop-in run restores the behaviour.
2. **The pending counter is consistent on every path** (utils.c, `pending_done` and the new callbacks).
   - The `session/auto` callback raises `pending` for the login1 seat proxy and the LightDM lookup before it calls its own `pending_done`.
   - `dm_seat_lookup` starts with `pending = 1`, adds one per session proxy, and calls `pending_done(data)` exactly once, after it may have started the DM seat proxy.
   - GIO async callbacks never run synchronously, so the counter cannot reach zero early.
   - Each failure case is closed:

     | Case | What happens |
     |---|---|
     | Error or cancellation | `lookup_proxy_finish` returns NULL, and every callback still decrements |
     | No LightDM (DO_NOT_AUTO_START) | No cached `Sessions`, so dm_seat stays NULL |
     | Zero sessions | Same as no LightDM |
     | Several seats | `g_warning` and dm_seat stays NULL (fail-closed) |
3. **Cancellation, memory and references are correct.**
   - Every new async call passes `data->cancellable` (or `lookup->data->cancellable`).
   - Every GVariant from `cached_property_is` is unreffed or cleared on every branch. `user_name` is cleared even when only the Seat check fails.
   - Every proxy is unreffed. `"&o"` and `"(u&o)"` with a NULL out-argument are valid GVariant usage.
   - I found no double free and no leak.
4. **The globals and their ordering are safe.**
   - `backend_get` is called once per process (service.c:1355), and the two statics are set before `pending` reaches zero.
   - users.c and guest.c call ListSessions only from `set_login1_manager`, which runs inside `on_proxies_ready` after the lookup. So the helpers cannot be read before the lookup completes.
   - A repeated call (the disabled unit tests) only replaces the statics with `g_free` and a new copy, which is harmless.
5. **The guards and the fail-closed invariant hold.**
   - The values are taken only when `uid == getuid()` and `Class == "user"`.
   - The seat comes from logind's own `Seat` property, and the login1 path is built from it exactly as before from XDG_SEAT.
   - The LightDM seat path is LightDM's own object path.
   - There is no default seat.
   - `g_get_user_name()` resolves through the passwd entry of the real uid, so it matches LightDM's `UserName`.
   - Mixed environments:
     - XDG_SEAT_PATH set with the pair unset: logind lookup plus the environment's dm_seat, and no LightDM lookup.
     - Pair set with XDG_SEAT_PATH unset: same as before the change.
6. **DC conditions C1-C3 are met.**
   - C1: the LightDM lookup runs only inside the accepted branch and only with a non-empty seat (b445fca).
   - C2: `session_env_is_set()` treats XDG_SEAT and XDG_SESSION_ID as one pair, in both the helpers and the proxy setup.
   - C3: logs/16b replaces the failed read. Its `env:` line is empty with no error, from the committed script whose sha256 starts e1d977e8. The "root read … 29" lines come from a command that is not in the card; this is minor provenance only.
7. **Test 10 (seatless) exercises the new path,** since `seatless.sh` uses `env -u` on all three variables. Its evidence is only negative, though: no seat match rules and 0 warnings. No line shows that the `session/auto` lookup ran and found an empty seat. That is acceptable, because the outcome is the same either way.
8. **Tests 1-11 on the gated build match their logs.**
   - logs/38: 5 of 5 runs reached tty9 in 0.119-0.124 s, with 0 warnings each.
   - logs/39 and shots/h5: Test Two is preselected and shows the logged-in tick.
   - logs/36 and shots/h2: the greeter opens with Test Two selected.
   - logs/37: both users' instances report correct state.
   - logs/31 and 33: seat match rules with 0 and with 3 variables.
   - logs/34: restart after SIGSEGV.
   - logs/40: greeter instance unchanged, with no seat rules.
   - logs/30 ties the installed deb to the gated sha256.
   - The invalid run in logs/26 is marked as such and was repeated (6b), and logs/27 shows the watchdog was not hit.
9. **Guest path: shown by reasoning only.** This cannot be tested, because logs/13 shows `HasGuestAccount = false` and no guest-account script. The guest.c change is the same two-line helper swap as users.c, and `my_switch_to_guest` depends on the same dm_seat that tests 1-3 show working. I accept this as a stated gap.
10. **No unit tests ran.** Upstream's CMakeLists.txt:53-54 has `enable_testing()` and `add_subdirectory(tests)` commented out, and this was already so at 47aac89. Nothing in the claim depends on unit tests. The evidence is the live runtime tests, so this is a gap, not a blocker.
11. **Scope is correct.**
    - The diff 47aac89..b445fca touches only utils.c, utils.h, users.c, guest.c and debian/changelog.
    - There is no unit file, lock screen, unity, lock-guard or greeter change.
    - The fix is at the right layer: the service finds its own session the way gnome-shell does, without putting session-specific values back into the shared user manager.
    - It edits source directly, with no `debian/patches`. The package is format 1.0 and +unity1 set that precedent, so this is consistent, but it differs from the CLAUDE.md quilt convention.
12. **Wording (non-blocking).** The changelog in 21334a9 was written before b445fca and does not mention that the LightDM lookup now requires a session with a seat. It is still accurate in substance.

## Not proven

- A direct read of the unmodified service's environment (finding 1).
- A positive trace of the `session/auto` lookup in the seatless case (finding 7).
- The guest switch end to end (finding 9).
- The package's unit tests, which upstream disables (finding 10).
- Behaviour with several seats or XDMCP: the several-seats branch is reasoned about only and has no runtime test.

# Verifier, UNITY-20261214-003, round 2 (2026-12-16)

```text
verdict: PASS
finding: PATCH_CORRECT
review_status: REVIEWED
independent_reproduction_required: false
```

The menu that did not open stays a documented observation with a follow-up, not a blocker. I reviewed card commit 6a82249 only. I operated no VM and built nothing.

## 1. Do the cold-boot runs establish tests 1-7 and 9-11?

Yes, on the gated deb in boot 03:05:07 (logs/50:1).

- **The suspend.** logs/27 shows 0 watchdog lines. logind, journald and resolved all have NRestarts 0 and no lines after 02:47. Every "Killing process" line is a session-scope, gvfs or document-portal stop. Nothing suggests the suspend affected the earlier runs, and the cold reruns make the point moot.
- **Test 1.** logs/57 has 5 of 5 runs reaching tty9 in 0.117-0.131 s, each with a new greeter session c4-c8 and 0 warnings. logs/63 adds 20 of 20 runs to tty9 through the menu. Those 20 are weaker evidence: they check only the VT, with no session list and no warning count.
- **Test 2.** The first attempt in logs/58 failed: the VT stayed tty7, because the menu never opened. The second attempt at 01:14:04Z reached tty9 with 0 warnings, and shots/k2 shows Test Two preselected with the logged-in tick. It is established, on one run.
- **Test 3.** logs/55 shows tty8 with LockedHint yes and 0 warnings. shots/k1 is the evidence that the greeter showed Test Two. I did not open k1.
- **Test 4.** logs/54 shows tty8 with LockedHint yes, 0 warnings, then the unlock.
- **Test 5.** logs/56 shows both instances reporting `['t003u2','mike']`, each with its own active-user, and the switch to Mike reaching tty9 with 0 warnings.
- **Test 6.** logs/50 shows the login1 seat0 and LightDM Seat0 match rules with XDG_SEAT* at 0.
- **Test 7.** logs/64 shows 0 of 29 variables, `active-user ''`, `[]`, no seat rules and 0 warnings.
- **Test 9.** logs/52 shows 3 variables present when set, and the lookup again at 0 when removed. Both give the same rules.
- **Test 10.** logs/51 shows no seat rules and 0 warnings. As in round 1, this is negative evidence only.
- **Test 11.** logs/53 shows NRestarts 1 and the same state and rules after SIGSEGV. The cold boot binding to a new session (session 4, logs/50) covers the fresh-login half. The repeated `systemctl restart lightdm` part was not redone cold; it stays from logs/31 and 34. I accept that.

## 2. The lock screen session menu that did not open

**What the record shows** (logs/58, logs/59, shots/m1):

- The indicator is highlighted and no popup appears; the clock and sound indicators work.
- indicator-session made no call and logged 0 warnings.
- Its `desktop_lockscreen` menu was exported complete at that moment.
- The lock screen panel (pid 11293) started at 03:12:20.49, about 11 s after the previous greeter trip ended (compiz auth cancelled at 03:12:09).
- After a relock the menu opened, and 40 more locks opened 40 of 40 (logs/61, 63).

**Is it plausibly caused by the change? Yes, plausibly. The mechanism is concrete, though not proven.**

1. users.c:390-398 counts every logind session on our seat, whatever its class. That includes the greeter's uid 109 session.
2. So with this fix, every greeter start and end changes `logins`.
3. `set_logins` (users.c:159-180) then emits `user-changed`, and the service's `on_user_changed` → `add_user` → `rebuild_switch_section_soon` (service.c:229-258) runs.
4. Section 0 of the lockscreen submenu is then rebuilt 500 ms later (service.c:1143-1147, 1174-1190).
5. users.c also re-lists sessions 5 s after each session-removed signal (`update_session_list_twice`). So a rebuild can land several seconds after the greeter ends, which is close to when the lock screen panel starts and subscribes to the menu.

With +unity1, `logins` was always empty (no seat), so this rebuild never happened. The fix adds no new rebuild path. It restores upstream's original behaviour, which this code had whenever XDG_SEAT was set. That suggests the underlying race, if it is one, belongs to the panel or menu client side (unity-panel-service in lock-screen mode).

**Blocker or documented observation? A documented observation.** My reasons:

- It happened once in about 80 openings, and the next lock recovered it.
- indicator-session behaved correctly: the menu was exported and no warning was logged.
- Without the fix, the same menu's switch items did nothing at all, so the fix is a large net gain.
- If it is the rebuild race, the defect is in how the panel follows a menu change. The fix makes it reachable but does not create it.

It must be recorded in the card with the hypothesis above, not only "cause not known", and carried as a follow-up task.

**The loops do not exclude it.**
- logs/61 has no greeter trip at all.
- logs/63 waits 7 s after the lock (`WAIT` default, greeterloop.sh:12). lockswitch.sh, the failing run, clicked about 5 s after the lock (lockswitch.sh:14).
- logs/63 ends each greeter trip by `loginctl unlock-session` and `chvt 7`, not by a password in the greeter as in the failure.

So the 40 of 40 shows the failure is rare. It does not show the failure is unrelated.

**What would separate the two causes:**
1. **Timestamps.** Run `busctl --user monitor com.canonical.indicator.session` (or dbus-monitor for `org.gtk.Menus.Changed`) together with the system journal's `Removed session cN` lines and the lock screen panel's start time. On a failure, check whether a Changed signal for the lockscreen menu falls between the panel's start and its `org.gtk.Menus.Start`. A failure with no Changed signal near panel start clears the change.
2. **Forced timing.** Trigger a switch-section rebuild at controlled offsets (0-3 s) after the lock screen panel starts. A logind session add or remove on seat0 does it on the fix. The user-show-menu toggle, `user_show_menu_changed` at service.c:270-279, works on both builds.
   - Run it on both +unity1 and +unity2, using `greeterloop.sh … dmtool` for +unity1.
   - If +unity1 also fails when the rebuild hits that window, the race is in the panel, and the fix only makes it more frequent.
   - If neither fails, the hypothesis is weakened.
3. **Exact replay.** Rerun greeterloop with `WAIT=5` and with the greeter ended through the greeter's own unlock, to match the failing sequence.

At about 1 failure in 80, a plain count comparison between builds would need several hundred runs per build, so (1) and (2) are the efficient tests.

**A possible narrowing, only if the follow-up shows causation.** Counting only class-`user` sessions in users.c's `logins` would stop the greeter-driven rebuilds. That would be a separate, deliberate change to upstream semantics. It is not needed for this task.

## 3. Verdict change

None: still **PASS** (`PATCH_CORRECT`), **REVIEWED**.

## Not proven

- Whether the menu failure in logs/59 is caused by the fix's menu rebuilds or is an existing lock screen panel race (see section 2).
- Test 2 passed cold on one successful run only.
- logs/63 does not check warnings or greeter sessions per run.
- The other round-1 gaps stand: guest switching end to end, the package's unit tests (disabled upstream), several seats or XDMCP, and a direct read of the unmodified service's environment.
