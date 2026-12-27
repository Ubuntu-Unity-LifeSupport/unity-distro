# UNITY-20261222-013: light-locker, a lock with Unity's log-out dialog open

Released in light-locker 1.8.0-3ubuntu4+unity9. The card of that release is
[UNITY-20261223-021](../UNITY-20261223-021-light-locker-idle-lock/README.md); this one covers patch 0017 only. Unity's
own part went out with unity +unity26.

**Problem.** Unity's log-out, restart and shut-down dialog holds the keyboard while it is open, so light-locker could
not lock in the session. The lock went through the login screen only.

**Change.** When the keyboard is taken, light-locker asks logind to lock its own session. Unity closes the dialog on
that request, as with its close button, and light-locker locks within the same second. It asks only for the session in
front, not with the lid closed or late locking, and at most once in 5 s.

**Tests.** `make check`: test-own-lock and test-grab-bounded. On the test machine: lock request with the dialog open, 5
of 5 locked in the session; suspend with the dialog open, first series 5 of 5; after three such suspends the session was
still locked at all 9 returns to it. With the shell held up on purpose the lock went through the display manager about
1 s after the request, 5 of 5. The later count of 20 suspends on the released program is in the release's card.

**Limits.** At a suspend this is a race against the shell. light-locker asked 2 to 63 ms after the sleep was announced;
in the runs that were held the dialog closed 12 to 75 ms after it, once 265 ms. When the race is lost the session is
behind the login screen. Only the log-out form of the dialog was run.
