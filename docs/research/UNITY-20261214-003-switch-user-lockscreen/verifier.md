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

This replaces my round 2 report sent earlier. It adds the check of db77b13 (logs/65, README section 3.1). I operated no VM and built nothing.

## 1. Do the cold-boot runs establish tests 1-7 and 9-11?

Yes, on the gated deb 9271f537 in boot 03:05:07 (logs/50:1). The suspend in the earlier boot left no damage: logs/27 has 0 watchdog lines, and logind, journald and resolved all have NRestarts 0.

| Test | Result |
|---|---|
| 1. Lock screen, Switch Account | logs/57: 5 of 5 to tty9 in 0.117-0.131 s, each with a new greeter session c4-c8 and 0 warnings. logs/63: 20 of 20 to tty9; it checks only the VT. |
| 2. Lock screen, Test Two | One passing run: logs/58 second attempt at 01:14:04Z, tty9, 0 warnings. shots/k2 shows Test Two preselected with the logged-in tick. |
| 3. Normal panel, Test Two | logs/55: tty8, locked, 0 warnings. shots/k1 is cited for the greeter; I did not open it. |
| 4. Normal panel, Lock/Switch | logs/54: tty8, 0 warnings. |
| 5. User list | logs/56: both instances report `['t003u2','mike']`; the switch to Mike reached tty9 with 0 warnings. |
| 6. Seat proxies | logs/50: login1 and LightDM seat rules, no XDG_SEAT*. |
| 7. Greeter instance | logs/64: 0 of 29 variables, `[]`, no seat rules, 0 warnings. |
| 9. Variables set | logs/52: 3 variables used when set; 0 and the lookup when removed. |
| 10. Seatless | logs/51: no seat rules, 0 warnings. As before, this is negative evidence only. |
| 11. Crash and re-login | logs/53: NRestarts 1, same state and rules. The `systemctl restart lightdm` part was not redone cold and rests on logs/31 and 34. |

## 2. The menu that did not open, and the coordinator's checks (logs/65)

**Harness: accepted.** No input device was added in that window; the last lines are from boot. The menu also stayed unopenable 20 s and more later. That rules out a timing artefact of the clicks.

**Code path: the conclusion holds, but the README states the mechanism wrongly.**

The README says users.c re-lists 5 s after the c8 removal, so the last possible rebuild was at 03:12:14. users.c:440-453 does not work that way. `update_session_list_twice` arms the 5 s timer only when `update_list_tag == 0`, and does not re-arm a pending one. The actual sequence:

| Time | Event | Effect |
|---|---|---|
| 03:12:06.66 | Session 27 removed (mike, no seat) | Immediate re-list; the 5 s timer is armed and fires about 11.7-12.7 (`g_timeout_add_seconds` rounds to whole seconds) |
| 03:12:09.06 | Greeter session c8 removed | Immediate re-list, timer not re-armed. This re-list drops uid 109 from `logins` (users.c:159-180), so `user-changed` fires and the switch section is rebuilt about 500 ms later (service.c:1174-1190), at about 03:12:09.6 |
| 03:12:17.21 | Session 29 opened (mike ssh, no seat) | Re-list |
| 03:12:19.30 | Session 28 removed | Immediate re-list, plus a new timer firing about 03:12:24.3-25.3, close to the indicator click at about 03:12:25 |

So re-lists did run while the panel was alive, and one may have run right at the click. None of them could rebuild anything:
- The set of seat0 uids stayed {mike, t003u2}, so `set_logins` emits nothing.
- `active_uid` stayed mike, so `set_active_uid` (users.c:142-155) emits nothing.

I also checked the other triggers that the seat proxies newly enable:
- `notify::active-session` on the login1 seat (users.c:486-500, guest.c:205-212) only starts a re-list.
- `notify::can-multi-session` (actions.c:153-178) would rebuild the switch and session sections, but the property is constant.
- `has-guest-account` stays false.
- seat0's active session went back to 4 at about 03:12:09, according to the lightdm log in logs/59.

One older path may have fired: the session 29 login at 03:12:17 could have made accountsservice emit `Changed` for mike (users.c:214). +unity1 has that path too, and it would land before the panel started anyway.

**Conclusion.** From the code and logs/65, no switch-section rebuild could have happened after about 03:12:10, while the panel started at 03:12:20.84. The panel loads the menu fresh when it starts, so an earlier rebuild cannot have reached it. This instance is not attributable to the change. It stays a documented observation on the lock screen panel, not a blocker.

This is an inference from code and the journal. No D-Bus trace recorded the rebuilds. If the failure recurs, run `busctl --user monitor com.canonical.indicator.session` alongside the panel's start time. That would confirm it directly.

**README fix needed (wording only).** Replace "users.c re-lists 5 s after a removal, so the last possible user-section rebuild was at 03:12:14" with something like: "users.c kept re-listing sessions up to about the click, at 03:12:17, 03:12:19 and about 03:12:24-25. The set of seat0 users and our own session's user did not change after the c8 removal at 03:12:09.06, so no rebuild followed. The last possible user-section rebuild was at about 03:12:09.6, before the panel started at 03:12:20.84."

## 3. Verdict change

None: still **PASS** (`PATCH_CORRECT`), **REVIEWED**. The README wording fix in section 2 is expected before the gate but does not change the verdict.

## Not proven

- The cause of the one menu failure. The change is excluded for this instance by inference only, with no D-Bus trace.
- Test 2 passed cold on one successful run only.
- logs/63 does not check warnings or greeter sessions per run.
- The round-1 gaps stand: guest switching end to end, the package's unit tests (disabled upstream), several seats or XDMCP, and a direct read of the unmodified service's environment.
