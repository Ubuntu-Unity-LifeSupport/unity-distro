# UNITY-20261201-003: the screen locker in the Unity session no longer depends on start order (light-locker +unity6, unity +unity15)

Agent A, target `target-desktop`. light-locker 1.8.0-3ubuntu4+unity6 published 2026-12-01 21:09:19Z
(UNITY-20261201-003, snapshot unity-resolute-20261201-003, `gate-ll/`; default branch `unity/resolute`
fast-forwarded 706498a..669eb69); unity 7.7.1+26.04.20260306-0ubuntu3+unity15 published 2026-12-01 21:34:47Z
(UNITY-20261201-009, snapshot unity-resolute-20261201-009, `gate-unity/`; default branch `unity/resolute`
fast-forwarded a97045b1..ca2287d6). Includes UNITY-20261129-002 (light-locker
could not come back once it had ended). Residuals: UNITY-20261201-005.

## What was wrong

UNITY-20261008-006 made light-locker the screen locker of the Unity session,
with Unity's own lockscreen as the fallback when light-locker is absent. Which
of the two actually ran was decided by who first owned
`org.gnome.ScreenSaver`:

- Unity owns the name with `G_BUS_NAME_OWNER_FLAGS_REPLACE` and without
  `ALLOW_REPLACEMENT` (`lockscreen/ScreenSaverDBusManager.cpp`).
- light-locker +unity5 in a Unity session exits ("screensaver already
  running") when the name has an owner (`gs-listener-dbus.c`,
  `dbus_bus_name_has_owner`, then `DBUS_NAME_FLAG_DO_NOT_QUEUE`).
- light-locker is started by cinnamon-session in its APPLICATION phase, from
  `/etc/xdg/autostart/light-locker.desktop`. That file says
  `NotShowIn=GNOME;Unity;`; it is started anyway because cinnamon-session
  compares the whole `Unity:Unity7:ubuntu` as one desktop name
  (`csm-autostart-app.c`; the same starts `print-applet`). Each earlier phase
  waits up to 30 s for its apps (`csm-manager.c`, `CSM_MANAGER_PHASE_TIMEOUT`).

On three cold boots on `target-desktop` light-locker started 6.8-9.7 s after
cinnamon-session and won; on `target-desktop-2` it started about 118 s after
boot and exited because compiz owned the name (UNITY-20261017-003). A
light-locker restarted after Unity had the name exited the same way
(UNITY-20261129-002).

Deterministic reproduction (2026-12-01 18:31Z, light-locker +unity5, unity
+unity14): light-locker owned both names; after `kill -TERM` compiz took
`org.gnome.ScreenSaver`; light-locker started again exited 1 with "screensaver
already running in this session" and compiz kept the name.

Existing fixes: none. unity 7.7.1+26.04.20260306-0ubuntu3 is the newest in
every series and `ubuntu/devel` of gitlab.com/ubuntu-unity/unity still owns the
name with `REPLACE` only; light-locker 1.8.0-3 (Debian, also sid),
1.8.0-3ubuntu4 (Ubuntu) and upstream master 7587b53954a4 keep the owner check.
Related reports, not this conflict: the-cavalry/light-locker#87, #54, #158;
LP light-locker 1605899, 1616245; LP unity 1327902.

## What is fixed

The locker is still chosen by D-Bus name ownership, but the name can now move
from Unity to light-locker whatever the start order, and back when light-locker
goes away.

light-locker 1.8.0-3ubuntu4+unity6:

- `0012`: in a Unity session light-locker requests `org.gnome.ScreenSaver`
  with `DBUS_NAME_FLAG_REPLACE_EXISTING | DBUS_NAME_FLAG_DO_NOT_QUEUE` instead
  of checking for an owner first. An owner that allows replacement (Unity)
  gives the name up; any other owner (a running light-locker) keeps it and the
  new one exits as before. In a Unity session light-locker no longer writes
  `SetLockedHint(false)` when it takes the name: the previous locker is Unity,
  which may still be locked and clears its own hint. Other desktops are
  unchanged.
- `0013`: tests in `make check`.
- `debian/light-locker-unity.desktop` (installed to `/etc/xdg/autostart`):
  `OnlyShowIn=Unity;`, `X-systemd-skip=true`. `light-locker.desktop` is
  unchanged. Today cinnamon-session starts `light-locker.desktop` (the
  whole-string comparison) and disables the new file; once it compares the
  names one by one, `light-locker.desktop` is disabled and the new file starts.
  systemd's xdg-autostart generator skips both. The launch therefore no longer
  depends on that cinnamon-session behaviour, which stays as it is here
  (UNITY-20261017-001).

unity 7.7.1+26.04.20260306-0ubuntu3+unity15:

- Unity owns `org.gnome.ScreenSaver` with `REPLACE | ALLOW_REPLACEMENT` and
  stays queued when replaced, so it becomes the locker again when the other
  one goes away (and locks if logind's LockedHint says the session is locked,
  as in +unity14).
- A lock Unity shows keeps its shields until the user unlocks it, whoever owns
  the name; Unity writes LockedHint for every lock it shows itself
  (`writes_locked_hint = owner || Unity locked`).
- While Unity's own lock is up it forwards no Lock and no idle blank to the
  owner.
- A lock still pending when Unity loses the name (the grab retry): Unity keeps
  its blank window and grab, forwards Lock to the new owner and drops its own
  lock only when LockedHint changes from false to true after the forward. With
  no such change within 2 s, a failed call, or the name back at Unity, it
  finishes its own lock.
- Unity starting as a queued owner while LockedHint is true, not written by
  Unity and Unity not locked (Unity was locked, light-locker took the name,
  compiz crashed): Unity forwards Lock to the owner once the logind session is
  known.
- The session manager reports LockedHint changes and whether Unity wrote the
  current hint; `DBusServer` logs a name lost by an owner that allows
  replacement at INFO. `UnityCore/SessionManager.h` gains the property
  `wrote_locked_hint` (header layout change, as in +unity13; the only consumer
  is unity itself, which depends on `libunity-core-6.0-9 (= ${binary:Version})`).

No new Breaks: a new light-locker with an old Unity gets "name exists" and
exits as today; a new Unity with an old light-locker is not replaced (the old
light-locker exits on the owner check) as today. The existing
`unity Breaks light-locker (<< 1.8.0-3ubuntu4+unity5)` stays.

Design reviewed by the Design Challenger in four rounds (APPROVE on round 4).
Verifier: PASS (light-locker `669eb69`, unity `ca2287d6`; make check and unit
tests re-run red and green).

## Checks

- **make check** (light-locker, `build-ll/`): test-lock-after and
  test-listener-inhibit pass. With 0013 and without 0012
  (`build-ll-redtests-on-base/`): four listener-acquire cases fail
  (three Unity cases expect no SetLockedHint, and the replaceable owner case).
- **Unit tests** (unity, built with tests enabled outside the package build,
  `dev/ut/`): glib-dbus-server 23/23, gnome-session-manager 54/54,
  screensaver-dbus-manager 19/19 (three runs), lockscreen-controller 40/40
  (three runs). The base tree with the session-manager API commit and the
  tests (and the `StandaloneWindowManager` test hook): screensaver-dbus-manager
  3 and lockscreen-controller 9 of the new tests fail. `LegacyIdleBlanksAndLocks` (+unity14) waited 500 ms for a lock
  armed with a 0 s `TimeoutSeconds`, which runs on the 1 s timer granularity;
  it failed 1 of 5 runs on the base tree (`dev/ut/ut2-red-legacy-repeat.log`)
  and now waits 2 s.
- **Target** (`target-dev/`, development builds `build-ll/` and
  `build-unity-dev-c3279700/`, same code as `build-unity/`; tests changed
  since):
  - quirk present, cold boot: one light-locker, started by cinnamon-session,
    no `app-light-locker*` systemd unit, light-locker owns both names
    (`launchers-boot1-quirk.txt`); with cinnamon-session `--debug`:
    `light-locker-unity.desktop is-disabled:1`, `light-locker.desktop` started
    (`launchers-boot2-quirk-debug.txt`).
  - quirk fix simulated (`DesktopName=Unity` in cinnamon-session's
    `unity.session`, restored afterwards), cold boot: `light-locker.desktop
    not for Unity`, `light-locker-unity.desktop` started, one light-locker, no
    systemd unit (`launchers-boot3-quirk-fixed-sim.txt`); print-applet is not
    started either.
  - K1: light-locker ended, Unity took the name, light-locker started again
    took it back (`t-k1.txt`).
  - lock through light-locker: LockedHint yes, greeter on VT 8 (`t-lock1.txt`).
  - kill -9 of light-locker while locked: Unity took the name and locked at
    once, LockedHint stayed yes; after Ctrl+Alt+F7 (`t-kill9.txt`) and without
    it (`t-kill9b.txt`, `kill9-vt7-unity-lock.png`) VT 7 shows Unity's lock;
    unlock clears the hint.
  - light-locker taking the name while Unity's lock is up: LockedHint stays
    yes, Unity's lock stays on VT 7, no greeter; Unity's Lock and PromptLock
    do nothing more (`t-tl.txt`).
  - compiz crash while locked: see private follow-up.
  - second light-locker while one runs: exits with "GNOME screensaver already
    running", the first keeps the name, the hint is not touched (`t-dup.txt`).
  - Note: `loginctl unlock-session` unlocks the session but leaves LightDM's
    greeter on VT 8 (`vt8-lightdm-greeter-after-unlock-session.png`).
- **Gated target test** (`gate-ll/target-test.txt`, also `gate-unity/`): the
  gated light-locker build and the unity build `build-unity/` on the published
  stack, cold boot: one launcher, K1, kill -9 while locked, takeover while
  Unity's lock is up, a second light-locker, no crash file. PASS.
- Target notes:
  - Not valid, kept for the record: in `t-kill9.txt` the first two lines and
    in `t-k1b.txt` light-locker was started from the ssh session and the lock
    was sent to that session.

## Residuals (UNITY-20261201-005)

- Suspend or `loginctl lock-session` while Unity's lock is up after a
  takeover: light-locker locks too (two unlocks), and its unlock clears the
  hint before Unity's.
- No post-lock blank after a takeover while Unity's lock is up.
- Legacy fallback: a screen-reader switch during a pending lock usually ends in
  Unity's fallback lock, possibly with gnome-screensaver's as well.
- LockedHint already true when a pending lock is forwarded: Unity locks after
  2 s, possibly two unlocks.
- A pending lock forwarded to light-locker is unlikely to be confirmed within
  2 s: the lock was pending because another client holds the grab, and
  light-locker retries its own grab for up to about 8 s before it locks. Unity
  then locks itself and light-locker's greeter follows: two unlocks, the
  session is not left unlocked. Not measured on target.
- `com.canonical.Unity.Session.ActivateScreenSaver` (and Unity's Lock while
  locking is disabled) still forwards SetActive(true) to the owner while
  Unity's lock is up: light-locker blanks over Unity's lock.
