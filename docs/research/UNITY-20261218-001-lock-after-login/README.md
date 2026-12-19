# UNITY-20261218-001: a lock or suspend right after login locks the session

Package: unity-session 49.4+unity8 (on the published +unity7).

## Symptom

A screen lock or a suspend requested in the first moments after logging in
did not always lock the session.

## Change

unity-session-lock-fallback locks an active Unity session through LightDM
when a lock was requested, or the system suspends, and no screen locker has
locked the session. LightDM shows its greeter with the unlock prompt, the
same way light-locker locks.

What runs, and with which rights:
- /usr/lib/systemd/system-sleep/unity-session-lock-fallback: run as root by
  systemd before every sleep. It checks the active sessions and, for an
  unlocked Unity X11 session, asks LightDM to lock it. It delays the sleep
  by at most a few seconds and never stops it.
- unity-session-lock-fallback.service: a system service, root, sandboxed
  (no capabilities except CAP_SETUID and CAP_SETGID, no network, read-only
  system and home directories). It reacts to logind's lock requests for a
  session, ignoring any sent by other programs, and, when the session is
  still unlocked shortly after, asks LightDM to lock it.
- /usr/libexec/unity-session-lock-fallback: the helper both use.

What it reads:
- from logind: each session's class, type, desktop, seat, whether it is
  active and whether it is locked;
- from LightDM: its sessions and their user names;
- the session owner's settings, read in a process running with the owner's
  user and group ids (root reads none of the owner's files): the
  lock-on-suspend setting of the screen locker in use (light-locker's
  apps.light-locker lock-on-suspend, or Unity's
  org.gnome.desktop.screensaver ubuntu-lock-on-suspend) and
  org.gnome.desktop.lockdown disable-lock-screen; which locker is in use is
  taken from the user's autostart entries, as cinnamon-session does.

What it calls: LightDM's Session.Lock. It never sets logind's lock state.

It never locks: a session nobody asked to lock, a session already locked or
not active, a non-Unity, remote or text session, a guest or password-less
account, or a user whose lock-on-suspend (for a suspend) or lock-screen
setting is off. If the user's settings cannot be read, it locks.

Each decision is one line in the journal (unity-session-lock-fallback).

Packaging: the service is enabled on install and restarted on upgrade; an
administrator's `systemctl disable` is kept. When unity-session is replaced
by a version without it, postrm stops it and removes its links and state.
No new dependency (python3, python3-gi and gir1.2-glib-2.0 were already
installed through unity).

## Tests

On target, with the published stack, light-locker and Unity each as the
screen locker, autologin and password login:
- locks and suspends requested right after login, and the user's settings
  that turn locking off;
- everyday locking with the service installed: keyboard shortcuts, the
  panel menu, idle lock, suspend and resume while locked, user switching,
  repeated suspends; the fallback did nothing where the screen locker
  locked;
- boots with no lock request: never locked;
- package install, upgrade, reinstall, downgrade, remove and purge.
The change was reviewed by a design reviewer before implementation and on
the patch, and by an independent verifier; see [verifier.md](verifier.md).

## Upstream

None.
