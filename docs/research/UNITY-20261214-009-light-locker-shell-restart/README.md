# UNITY-20261214-009: light-locker after a desktop shell restart while locked

Result: NOT_REPRODUCED (2026-12-18).

## Report

On 2026-12-14, during the tests of another task, light-locker stayed on its own lock screen after the desktop shell
(compiz, `unity7.service`) was restarted while light-locker held the lock. The LightDM greeter did not come up, and
only `loginctl unlock-session` freed the session. This happened in 3 of 3 runs, on unity +unity19 and on a test build,
with unity-session +unity5. Nothing typed reached the session.

## This round

Packages: light-locker 1.8.0-3ubuntu4+unity6, lightdm 1.32.0-6ubuntu4+unity2. light-locker was left as the session
started it. A terminal that records every key and click it receives was open behind the lock screen.

- Published stack (unity +unity22, unity-session +unity7, unity-settings-daemon +unity19, indicator-session +unity2),
  2 cold boots:
  - shell crashes by SIGSEGV (3) and SIGKILL (1), and one `systemctl --user restart unity7`;
  - locking with `loginctl lock-session` and with Ctrl+Alt+L;
  - one run with the screen blanking set to never.
- The 2026-12-14 stack (unity +unity19, unity-session +unity5, unity-settings-daemon +unity18, indicator-session
  +unity1), 1 cold boot:
  - two SIGSEGV runs, one with the screen blanking set to never;
  - one run of the exact 2026-12-14 test sequence.

In all 8 shell restarts while light-locker held the lock, the greeter came up on its own within 5-23 s, and the
password at the greeter unlocked the session. The recording terminal received nothing. light-locker kept the same
process and owned `org.gnome.ScreenSaver` and `org.freedesktop.ScreenSaver` throughout. Unity's lock guard was not
active during any light-locker lock.

## From the code (light-locker 1.8.0 with our patches)

- The switch to the greeter is light-locker's own `SwitchToGreeter` call to LightDM. It is made from a timer started when
  the lock window is shown, and from a delayed switch after locking. It is skipped while the session is not the active
  one or the screen is blanked.
- In a Unity session light-locker requests `org.gnome.ScreenSaver` without allowing replacement, so a restarted shell
  cannot take the name from it.

## Not covered

- Locking from the panel menu, with Super+L, and by the idle timeout were not run.
- The cause of the 2026-12-14 result is not known. A likely one is the state of that test session, which had run many
  earlier test blocks that end and restart light-locker. This cannot be shown now.

## Existing fixes

None found: upstream light-locker (1.9.0 and later commits), Debian, Launchpad and LightDM have no matching report or
change; every series ships 1.8.0.
