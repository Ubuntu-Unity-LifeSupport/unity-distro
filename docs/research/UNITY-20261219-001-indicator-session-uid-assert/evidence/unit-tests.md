# Unit test LogOutWithoutAccountsService

The package build does not run the unit tests: Ubuntu commented out
`add_subdirectory (tests)` in -0ubuntu3 ("gtest no longer supports C++11"), so
`dh_auto_test` does nothing. The shipped package carries only the users.c change.
The test was run in throw-away builds with the tests switched on (`-std=c++17`)
on the scratch branch `scratch/after-tests` of Ubuntu-Unity-LifeSupport/indicator-session
(never published):

- 93307dd: fix bdad7f9 + test + tests switched on; built with sbuild on chroot
  resolute-amd64-20261218T000000Z (after/scratch-sbuild-93307dd.log). test-service 21,
  test-actions 18, test-guest 5 passed. The new test crashed there: compare_user()
  on a NULL user, because the mocks quit the shared main loop when the Accounts name is
  lost or acquired, so wait_msec() returned before the cache refilled.
- 4c5e75e: the test waits with its own main-context loop (spin_msec) and checks that
  user-changed is emitted for the user after the name returns.

The test (tests/backend-dbus/test-users.cc at 4c5e75e): log a user in; release
org.freedesktop.Accounts on the mock bus connection (the user proxies lose their owner and
GLib empties their caches); remove the user's session; expect get_user() NULL while the uid
stays listed; request the name again; expect user-changed for the user and the user rebuilt
as offline.

Runs of test-users built from the 4c5e75e tree in a dev chroot (mmdebstrap of the same
snapshot, 20261218T000000Z, with the build dependencies), users.c swapped per run:

| users.c | result | log |
|---|---|---|
| b445fca (+unity2, before the fix) | abort: `users.c:583:my_get_user: assertion failed: (uid == accounts_user_get_uid (au))`, rc 134 | fail-before/test-users.log |
| the fix with on_user_properties_changed returning at once | the new test fails: no user-changed after the name returns (test-users.cc:330) | no-refresh-handler/test-users.log |
| the fix (sha256 e737cb43fc0d02a8..., identical in 90ccb2d, bdad7f9 and 4c5e75e) | 11/11 Users tests OK, 5 runs of 5 | after/test-users-run1..5.log |
