# UNITY-20261219-001: indicator-session-service aborts in my_get_user when accounts-daemon is gone

```yaml
task_id: UNITY-20261219-001
package: indicator-session
target_series: resolute
issue: local; indicator-session-service aborts with "users.c:583:my_get_user: assertion failed: (uid == accounts_user_get_uid (au))" at session end
status: REPRODUCED
issue_search_result: NOT_FOUND
source_version: 17.3.20+21.10.20210613.1-0ubuntu5+unity2
binary_version: 17.3.20+21.10.20210613.1-0ubuntu5+unity2
source_commit: b445fca2e6bb028ed6ec01941c2085886532aecc (Ubuntu-Unity-LifeSupport/indicator-session unity/resolute)
observed: >
  indicator-session-service aborts (SIGABRT) on the assertion above when logind removes the
  user's seat0 session after accounts-daemon has left the system bus. Seen once at a
  poweroff on target2; reproduced 2/2 on target with the steps below.
expected: >
  The service keeps running (or exits normally when stopped); a user whose account data is
  not available is never read as uid 0: the menu keeps the user's last good entry until the
  data is back, then rebuilds it.
reproduction: see "Reproduction" below
evidence: evidence/ (series-log.txt, ev-*.log, proxyscan.txt, core-proxy-finding.txt, stackscan.txt)
root_cause: see "Root cause" below
invariant: >
  users.c only reads an Accounts.User proxy whose cached properties are loaded and whose
  cached Uid equals the uid it is filed under; otherwise get_user() returns NULL for it and
  no record is filed.
existing_fix_result: NOT_FIXED
design_challenger_required: true
design_review_result: APPROVE
architectural_task: false
root_cause_mechanism: see "Root cause"
correct_layer: see "Design"
defensive_workaround_rejected: see "Design"
code_risks:
  ownership_lifetime: checked
  callbacks_cancellation: checked
  threading_reentrancy: checked
  ABI_API_file_list: checked
unknowns:
  - errors.ubuntu.com crash buckets (needs a login; we do not log in there)
  - newest revisions of the upstream bzr trunk.16.10 (not readable; Ubuntu ships none after 2021)
  - why the target2 crash produced a crash file although apport normally skips crashes in a shutting-down session
```

## Root cause

FACT, from the core of the +unity2 service recorded on target2 (evidence/stackscan.txt, proxyscan.txt,
core-proxy-finding.txt; glib/gio/gobject debug info by build id):

- The stack is main -> g_main_loop_run -> on_login1_manager_session_list_ready ->
  set_logins -> emit_user_changed -> "user-changed" -> service.c add_user ->
  indicator_session_users_get_user -> my_get_user -> g_assertion_message_expr.
- The only org.freedesktop.Accounts.User proxy for /org/freedesktop/Accounts/User1000 has
  name owner NULL and an empty property cache (table size 8, 0 nodes).

FACT, from GLib 2.88 source (evidence/existing-fix-discovery.txt): when a proxy's name owner
vanishes, on_name_owner_changed() empties the property cache unless
G_DBUS_PROXY_FLAGS_DO_NOT_LOAD_PROPERTIES is set. The generated getters then return defaults:
accounts_user_get_uid() 0, accounts_user_get_system_account() FALSE, the strings NULL. When
an owner appears again, GLib calls GetAll and sets the new owner only when it returns; if
GetAll fails (for example the restarted daemon no longer has that object), the proxy has an
owner and an empty cache.

So my_get_user() passes the system-account check and asserts 1000 == 0.

Why +unity2 reaches it: on_login1_manager_session_list_ready() (users.c:394) counts only
sessions on the service's own seat. Before UNITY-20261214-003 the seat id was NULL in the
systemd user service, no session matched, the login table never changed, and set_logins()
never emitted "user-changed" for a logout. Since +unity2 the service finds seat0, so the
removal of the user's seat0 session emits "user-changed" for that uid.

Order at poweroff (FACT, journal of U2-P6): accounts-daemon stopped at 18:12:08.07 (its
D-Bus re-activation was refused during shutdown), indicator-session got its stop at .371,
logind "Removed session 14" at .446, the service was gone at .485. The service crashes only
if it handles SessionRemoved in that window; 0 of 6 poweroffs on target hit it.

A logout cannot reach it: the session manager stops unity-session.target, and with it
indicator-session, before logind removes the session (U2-D1, U1-D2: no assertion even with
accounts-daemon stopped). The path is reached when the session ends while the user manager
stays up: the poweroff window above, `loginctl terminate-session`, or a session ending
while an ssh session or lingering keeps user@1000 running.

User impact (FACT): mostly invisible. apport is called for the abort but logs "happens for
shutting down session, ignoring", writes no crash file and shows nothing at the next login.
The crash file recorded on target2 shows it can surface.

## Reproduction

On target-desktop with the published stack, as mike, with an ssh session open so the user
manager stays up (evidence/ev-stopad-terminate.sh):

1. `sudo systemctl mask --runtime accounts-daemon.service; sudo systemctl stop accounts-daemon.service`
   (the mask stands in for shutdown, where re-activation is refused; without it a session
   process re-activates the daemon within about 30 ms);
2. wait 3 s: the service is still running;
3. `sudo loginctl terminate-session <mike's seat0 session>`;
4. the journal shows the assertion about 40 ms after logind's "Removed session";
5. `sudo systemctl unmask --runtime accounts-daemon.service`.

Results:
- +unity2: U2-T1, U2-T2: assertion, code=dumped status=6/ABRT (2/2);
- +unity1: U1-T1: the same service process survives, no assertion (0/1).

Passive series on +unity2 before this (alternating, evidence/series-log.txt): 6 poweroffs and
6 logouts, 0 assertions. At a 1-in-3 rate a 0/6 series has a probability of about 9 %, so it
does not contradict the 1-in-3 seen on target2; it only shows the poweroff window is narrow here.

## Existing fix

NOT_FIXED (evidence/existing-fix-discovery.txt): the assertion is unchanged in Ubuntu
-0ubuntu5 (resolute, a no-change rebuild; users.c last changed 2021), in the Ubuntu devel
branch, and in Ayatana's fork HEAD 69c8211 (src/backend-dbus/users.c:584). Debian ships only
ayatana-indicator-session. No Launchpad, Debian or GitHub report of this assertion.

## Design

Readers of the AccountsUser proxies in users.c and what an empty cache does to each:

| reader | reads | empty cache today |
|---|---|---|
| on_user_proxy_ready (new proxy) | system_account, then track_user: uid | a proxy made while the daemon is absent is filed as uid 0 and "user-added" is emitted for uid 0 |
| my_get_user | system_account, uid, user_name, real_name, icon_file, login_frequency | assertion (this crash) |
| my_activate_user | user_name | NULL: already logs "can't find user" and does nothing |
| untrack_user | object path only | not affected |
| on_user_changed | object path only | not affected |

Change (indicator-session +unity3, one patch in src/backend-dbus/users.c):

1. Two helpers read the cached "Uid" with g_dbus_proxy_get_cached_property() (the generated
   getter cannot tell "missing" from 0; Uid is type `t`, read with g_variant_get_uint64):
   `user_has_uid (au, &uid)` returns TRUE when the cached Uid exists, and
   `user_is_loaded (au, uid)` returns TRUE when it exists and equals `uid` (compared as
   guint64).
2. my_get_user(): replace `g_assert (uid == accounts_user_get_uid (au))` with
   user_is_loaded(), checked before the SystemAccount test; when it fails, return NULL.
   service.c's add_user() ignores a NULL user and keeps its last entry.
3. on_user_proxy_ready(): check user_has_uid() before the SystemAccount test and track a new
   proxy only when it passes, filed under that uid. A proxy whose GetAll failed is not filed
   as a phantom uid 0, which untrack_user() could never remove (it uses 0 for "not found").
   The previous record for the real uid stays and refills itself when the daemon returns.
4. track_user() also connects the proxy's g-properties-changed to emit_user_changed(uid);
   user_record_free() disconnects it (a second signal id in struct UserRecord). GLib emits
   g-properties-changed when the owner vanishes (all invalidated: my_get_user returns NULL and
   service.c keeps its entry) and when the cache is refilled (the entry is rebuilt with
   current data, including is_logged_in). Without it, an entry kept while the daemon was
   absent would stay stale, for example still marked logged in.
5. my_activate_user(): unchanged; its NULL path already covers an empty cache.

Why here: users.c is the only place that files proxies by uid and turns them into
IndicatorSessionUser records. The invariant (a record is built only from loaded account data
of that uid) belongs to that conversion; the property cache lifecycle is GLib's and correct.

Rejected:
- Reacting to the proxy's g-name-owner change (dropping the user, or re-creating proxies):
  more state (a second signal per record), and the user would vanish from the Switch section
  whenever accounts-daemon restarts, coming back only on the next Accounts signal or
  ListCachedUsers. It also does not cover an owner that reappears while GetAll fails, which
  leaves an owner and an empty cache.
- Only checking for a name owner in my_get_user(): misses that same case.
- Reverting the seat tracking of UNITY-20261214-003: it is what makes Switch Account work.
- Setting G_DBUS_PROXY_FLAGS_DO_NOT_LOAD_PROPERTIES / keeping stale caches: the proxies need
  loaded properties; stale data would hide real account changes.

Code risks:
- ownership/lifetime: g_dbus_proxy_get_cached_property() returns a new reference, released
  with g_variant_unref (or g_autoptr); no change to who owns proxies or records;
- callbacks/cancellation: one new signal handler per record (g-properties-changed), connected
  in track_user() and disconnected in user_record_free() together with the existing
  "changed" handler, so it cannot outlive the record; it only calls emit_user_changed(),
  which already checks that the uid is tracked;
- threading/reentrancy: everything runs on the main loop as before;
- ABI/API: internal static functions only; no file list change.

Design Challenger: APPROVE, no blocking findings; its recommendations (the refresh on
g-properties-changed, the two helper forms with a uint64 read, the daemon-restart and unit
tests) are part of the design above.

Regression scope (all as published in +unity2): Switch Account from the lock screen and from
the session menu, the user list with two users, logout and poweroff. Tests:
- the terminate-session reproduction: no assertion, the service keeps running or exits
  normally;
- a restart of accounts-daemon without a mask (it comes back through D-Bus activation) with
  two users logged in: the Switch section still lists both with the right logged-in marks;
- two-user Switch section and switching from the lock screen and the menu, logout, poweroff;
- a unit case in tests/backend-dbus/test-users.cc (run by dh_auto_test): drop the mock
  Accounts name, remove a session, expect no abort and get_user() returning NULL, then the
  name back and the user rebuilt;
- the package's whole test suite in the build.

## Implementation

indicator-session 17.3.20+21.10.20210613.1-0ubuntu5+unity3: commit `90ccb2d` (users.c) and `d6acebc`
(changelog) on Ubuntu-Unity-LifeSupport/indicator-session `a/UNITY-20261219-001`, on `b445fca`.
Changes 1-5 of the design; users.c only (+71 -9).

Build: sbuild on chroot resolute-amd64-20261218T000000Z, build-gate/ (manifest, log, dsc, source,
buildinfo). The package build runs no unit tests (Ubuntu switched them off in -0ubuntu3).

## Tests

- Unit test LogOutWithoutAccountsService in scratch builds with the tests switched on
  (evidence/unit-tests.md): before the fix it aborts on the field assertion; without the refresh
  handler it fails its user-changed check; with the fix 11/11 Users tests pass, 5 runs of 5. The
  scratch build of the fix also ran test-service (21), test-actions (18) and test-guest (5): all passed.
- Target (gate/target-test.txt): the reproduction 0/2 (2/2 on +unity2), another user's session ending
  while accounts-daemon is down, an accounts-daemon restart with two users logged in, switching from
  the menus, logout and poweroff: PASS.
