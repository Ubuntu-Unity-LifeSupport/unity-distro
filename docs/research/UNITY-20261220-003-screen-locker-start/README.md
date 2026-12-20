# UNITY-20261220-003: start the screen locker without GL

Package: unity-session 49.4+unity12 (on the published +unity11).

## Change

The screen locker (light-locker) that unity-session starts at the start of
a Unity session (/etc/X11/Xsession.d/53unity-session_light-locker, since
+unity11) is started with `GDK_GL=disable`. light-locker draws without GL,
so GTK no longer sets up GL when it starts. Nothing else changes; the
setting reaches only light-locker.

The file is a conffile: an unchanged copy is replaced on upgrade; a copy
an administrator changed is kept and dpkg asks about it as usual.

## Tests

On target after the upgrade from +unity11 and a reboot: cold boot with
autologin and password login, each with a lock requested at once; user
switching; Ctrl+Alt+L.
Every lock was checked with logind's LockedHint and the screen locker's
state. light-locker's lock window looks as before, and light-locker no
longer loads the GL libraries.

## Publication

- Source: commit d6bcf9c on Ubuntu-Unity-LifeSupport/unity-session
  branch a/UNITY-20261220-003-u12, on the published +unity11 526badd.
- Build, target test and repository steps: build-gate/ and gate/.
