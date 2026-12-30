# UNITY-20261230-001: programs of the desktop come back after a crash

Status: published 2026-12-30. unity-session 49.4+unity18 (`6be3f29`).

Six programs that systemd starts at login from `/etc/xdg/autostart` were gone
until the next login when they crashed:

| Program | Lost with it |
|---|---|
| polkit-gnome-authentication-agent-1 | the password window: no program can ask for administrator rights, `pkexec` fails |
| nm-applet | the network icon and its menu |
| indicator-application | icons of programs in the panel |
| ayatana-indicator-messages | the message menu |
| unity-fallback-mount-helper | mounting of disks that are plugged in |
| evolution-alarm-notify | calendar reminders |

## Cause

systemd makes a unit for each such entry with `Restart=no`. unity-session has a
drop-in with `Restart=on-failure` for entries that ask for
`X-GNOME-AutoRestart`. These six do not ask for it.

## Change

The six names are added to the list `AUTORESTART` in `debian/rules`; the drop-in
is the same: again after one second and at most five times in ten seconds;
after that the program is gone until the next login. Not
after exit status 1, because that is how these programs end when the X server
ends; a program that ends itself with status 1 stays away as before.

## Good to know

- The drop-ins hold for these programs in other desktops on the same machine
  too, where systemd starts them.
- If the password window is open when its program crashes, the program that
  asked gets "Not authorized". The next question works.
- An entry that is switched off has no unit, so nothing starts it.

## Not changed

nemo-desktop and unity-indicator-appearance are started by cinnamon-session, so
their drop-ins do nothing; nemo-desktop comes back once in 60 seconds, the other
one does not. update-notifier does not come back either.

The screen lock was not looked at here.

## Tests

`gate/target-test.txt`; records in `gate/rows.txt`. The table of all programs of
the session, made before the change, is in `gate/before.txt`.
