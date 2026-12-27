# UNITY-20261223-019: light-locker, a lock asked for while another console is in front

Released in light-locker 1.8.0-3ubuntu4+unity9. The card of that release is
[UNITY-20261223-021](../UNITY-20261223-021-light-locker-idle-lock/README.md); this one covers patch 0019 only.

**Problem.** When a lock was asked for while another console was in front and another program held the keyboard,
light-locker could not take the lock and forgot the request.

**Change.** The request is remembered. When the session comes back light-locker locks as for a new request, and through
the display manager at once if it still cannot. The request ends only when the lock is up, the session is unlocked, or
a request to the display manager has been sent. In a Unity session logind's own lock request is left to the session's
lock fallback service, so that only one of the two acts. The rest is on every desktop.

**Tests.** `make check`: test-own-lock; 9 of 9 hand-made faults in the new function caught. On the test machine, one run
each: the request made good at the return with the dialog open and with a program that ignores the lock; nothing sent
when the session was unlocked meanwhile; leaving again during the attempt; a second request that succeeds; logind's
request in the same state (the fallback service acts); the same in an Xfce session. One login screen and one password
wherever a lock was due.

**Limits.** Outside Unity the lock at the return takes as long as light-locker's old wait, 8 to 13 s. Not run: a suspend
while a text console is in front (the test machine's X server does not survive it), the lid.
