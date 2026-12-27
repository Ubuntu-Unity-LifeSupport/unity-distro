# UNITY-20261220-008: light-locker, a lock while another program holds the keyboard

Released in light-locker 1.8.0-3ubuntu4+unity9. The card of that release is
[UNITY-20261223-021](../UNITY-20261223-021-light-locker-idle-lock/README.md); this one covers patch 0014 only.

**Problem.** While another program held the keyboard, for example Unity's log-out dialog, light-locker tried for about
12 s to take it. In that time it answered no request, the login screen came only afterwards, and a suspend waited for
logind's time limit.

**Change.** In a Unity session the keyboard is tried every 100 ms for at most 1 s, then the lock goes through the
display manager. One request to the display manager is pending at a time. The suspend delay is held while the session
is locked, given up when a sleep is announced and the session is safe, at the latest after 2 s, and taken again at the
resume. The 1 s limit is for Unity; the rest is on every desktop. It needs lightdm +unity4 or later.

**Tests.** `make check`: test-grab-bounded and test-dm-request. On the test machine, one run each: two lock requests in
a row; the keyboard held by a program that ignores the lock (login screen asked for 0.95 s after the request); a suspend
in that state (asleep 2.8 s after the request, locked); a lock just before a suspend; two suspends in a row; a second
lock over a login screen. One login screen and one password in each. The rows without the program that holds the
keyboard were run again on the released program.

**Limits.** At a resume the login screen was asked for twice within a second in two runs; there was one login screen
each time.
