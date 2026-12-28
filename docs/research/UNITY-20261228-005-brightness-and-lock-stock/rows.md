# Rows

Columns of the lock rows: UTC, LockedHint/Active/VT, Unity IsLocked, org.gnome.ScreenSaver GetActive, monitor, light-locker pid, login screens, step.

## stock1

```
== stock1 2026-12-28 10:38:24 boot 936b794e kernel 7.0.0-56-generic
unity 7.7.1+26.04.20260306-0ubuntu3
unity-session 49.4
unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu6
light-locker 1.8.0-3ubuntu4
lightdm 1.32.0-6ubuntu4
cinnamon-session 6.4.2-1
indicator-session 17.3.20+21.10.20210613.1-0ubuntu5
xserver-xorg-core 2:21.1.22-1ubuntu1.3
-- 1. light-locker after the login
running: no; crash file: 07:56:09 _usr_bin_light-locker.1000.crash
org.gnome.ScreenSaver: compiz; org.freedesktop.ScreenSaver: unity-settings-; org.gnome.SessionManager: cinnamon-sessio
SessionIsActive: Error: GDBus.Error:org.freedesktop.DBus.Error.InvalidArgs: No such property “SessionIsActive”
(According to introspection data, you need to pass 'ss')
-- 2. locks
  10:38:26 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | start
  10:38:34 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll 4160 | greeters 0 | super+l
  10:38:46 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  10:38:55 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | ctrl+alt+l
  10:39:07 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  10:39:13 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | menu
  10:39:26 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  10:39:32 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | logind
  10:39:45 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
-- 3. by time: screen off after 1 minute, lock on, lock delay 0
  10:39:48 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | waiting
  30s: presence (<uint32 0>,)
  10:40:18 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | idle
  60s: presence (<uint32 0>,)
  10:40:48 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | idle
  75s: presence (<uint32 0>,)
  10:41:03 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | idle
  90s: presence (<uint32 0>,)
  10:41:18 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | idle
  120s: presence (<uint32 0>,)
  10:41:48 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | idle
  150s: presence (<uint32 0>,)
  10:42:18 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | idle
  10:42:23 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | a key
  BY TIME: NOT LOCKED
  10:42:23 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | end
DONE
```

## stock-default

```
== stock-default 2026-12-28 10:42:26 boot 936b794e cinnamon-session 6.4.2-1; light-locker 1.8.0-3ubuntu4;  org.gnome.desktop.session idle-delay=uint32 300 org.cinnamon.desktop.session idle-delay=uint32 900 lock-enabled=true lock-delay=uint32 0
0 s: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
1002 s: last look: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
a key: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
DONE
```

## stock-c60

```
== stock-c60 2026-12-28 10:59:20 boot 936b794e cinnamon-session 6.4.2-1; light-locker 1.8.0-3ubuntu4;  org.gnome.desktop.session idle-delay=uint32 300 org.cinnamon.desktop.session idle-delay=uint32 60 lock-enabled=true lock-delay=uint32 0
0 s: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
122 s: last look: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
a key: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
DONE
```

## b-g60

```
== b-g60 2026-12-28 11:13:59 boot 16a5c3c2 cinnamon-session 6.4.2-1+unity0~testonly1; light-locker 1.8.0-3ubuntu4;  org.gnome.desktop.session idle-delay=uint32 60 org.cinnamon.desktop.session idle-delay=uint32 900 lock-enabled=true lock-delay=uint32 0
0 s: presence=0 unity-locked=Error: GDBus.Error:org.freedesktop.DBus.Error.ServiceUnknown: The name com.canonical.Unity was not provided by any .service files hint=no vt=tty7  light-locker=
13 s: presence=0 unity-locked=false hint=no vt=tty7  light-locker=
101 s: last look: presence=0 unity-locked=false hint=no vt=tty7  light-locker=
a key: presence=0 unity-locked=false hint=no vt=tty7  light-locker=
DONE
```

## b-c60

```
== b-c60 2026-12-28 11:15:48 boot 16a5c3c2 cinnamon-session 6.4.2-1+unity0~testonly1; light-locker 1.8.0-3ubuntu4;  org.gnome.desktop.session idle-delay=uint32 300 org.cinnamon.desktop.session idle-delay=uint32 60 lock-enabled=true lock-delay=uint32 0
0 s: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
101 s: last look: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
a key: presence=0 unity-locked=false hint=no vt=tty7 Monitor-is-On light-locker=
DONE
```

## b

```
== b 2026-12-28 11:17:35 boot 16a5c3c2 kernel 7.0.0-56-generic
unity 7.7.1+26.04.20260306-0ubuntu3
unity-session 49.4
unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu6
light-locker 1.8.0-3ubuntu4
lightdm 1.32.0-6ubuntu4
cinnamon-session 6.4.2-1+unity0~testonly1
indicator-session 17.3.20+21.10.20210613.1-0ubuntu5
xserver-xorg-core 2:21.1.22-1ubuntu1.3
-- 1. light-locker after the login
running: no; crash file: 07:56:09 _usr_bin_light-locker.1000.crash
2026-12-28T13:13:56+02:00 target2 light-locker[2738]: session_id is not set, is /proc mounted with hidepid>0?
org.gnome.ScreenSaver: compiz; org.freedesktop.ScreenSaver: unity-settings-; org.gnome.SessionManager: cinnamon-sessio
SessionIsActive: (<true>,)
-- 2. locks
  11:17:37 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | start
  11:17:44 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | super+l
  11:17:56 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  11:18:05 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | ctrl+alt+l
  11:18:17 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  11:18:24 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | menu
  11:18:36 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  11:18:42 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll  | greeters 0 | logind
  11:18:54 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | after the password
  11:18:55 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll  | greeters 0 | end
DONE
```

## a2

```
== a2 2026-12-28 11:24:51 boot ce043148 kernel 7.0.0-56-generic
unity 7.7.1+26.04.20260306-0ubuntu3
unity-session 49.4
unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu6
light-locker 1.8.0-3ubuntu4+unity2
lightdm 1.32.0-6ubuntu4
cinnamon-session 6.4.2-1
indicator-session 17.3.20+21.10.20210613.1-0ubuntu5
xserver-xorg-core 2:21.1.22-1ubuntu1.3
-- 1. light-locker after the login
running: 2830 /usr/bin/light-locker; crash file: 07:56:09 _usr_bin_light-locker.1000.crash
org.gnome.ScreenSaver: light-locker; org.freedesktop.ScreenSaver: light-locker; org.gnome.SessionManager: cinnamon-sessio
SessionIsActive: Error: GDBus.Error:org.freedesktop.DBus.Error.InvalidArgs: No such property “SessionIsActive”
(According to introspection data, you need to pass 'ss')
-- 2. locks
  11:24:52 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | start
  11:25:09 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | super+l +15
  11:25:21 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | after the password
  11:25:43 | no/no/tty8 | unity  | saver (false,) | Monitor is On | ll 2830 | greeters 1 | ctrl+alt+l +15
  11:25:57 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | after the password
  11:26:14 | no/yes/tty7 | unity (true,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | menu +15
  11:26:25 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | after the password
  11:26:41 | no/no/tty8 | unity  | saver (false,) | Monitor is On | ll 2830 | greeters 1 | logind +15
  11:26:56 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | after the password
  11:26:57 | no/yes/tty7 | unity (false,) | saver (false,) | Monitor is On | ll 2830 | greeters 0 | end
DONE
```

b-g60: the monitor column is empty (the script started before the desktop was ready); `xset q` by hand at 66 s and 90 s: "Monitor is On". a2: only the looks 15 s after each step are listed.

## Baseline once more on unmodified Ubuntu, boot 144920c4, 2026-12-28 13:19Z

Ubuntu's packages only (unity-settings-daemon 0ubuntu6, cinnamon-session 6.4.2-1, light-locker 1.8.0-3ubuntu4), kernel 7.0.0-56, idle-delay 0 for these rows.

| Row | Runs | Result |
|---|---|---|
| Super+L, then no input for 60 s | 1 | locked by Unity. VOID for the screen: virtual machine, see below |
| Super+L | 3 | locked by Unity, one password |
| Ctrl+Alt+L | 3 | the same |
| menu | 3 | the same |
| `loginctl lock-session` | 3 | the same |
| light-locker | 1 boot | not running, a crash file is there (written by an earlier boot) |

## The pair on unmodified Ubuntu, boot 53152f3b, 2026-12-28 13:32Z

unity-settings-daemon 0ubuntu7~testonly4 and cinnamon-session ~testonly2 (idle value only); everything else Ubuntu's. Panel at 60 s, no input. `org.cinnamon.Muffin.IdleMonitor` has an owner; `SessionIsActive` does not exist.

| Run | Idle at | Locked by | Afterwards |
|---|---|---|---|
| 1, 13:32:50Z | 61 s | 70 s | one password |
| 2, 13:35:21Z | 62 s | 71 s | one password |

So the pair brings the lock by time back. The rows say nothing about the screen.

The same boot: Super+L, Ctrl+Alt+L, menu, `loginctl lock-session`: locked by Unity, one password, 3 runs each.

**Virtual machine.** unity-settings-daemon refuses every power mode when systemd reports virtualisation, so the screen rows above and a suspend row with the pair (no suspend in 270 s at a delay of 120 s) are VOID.
The code's own switch, the kernel parameter `gnome.is_vm=0`, turns the detection off; the rows below use it.

## The pair with SessionIsActive on top, boot 0e043245, 13:51Z, without the parameter

Locked by time by 75 s and by 71 s (2 runs, panel at 60 s), one password. `SessionIsActive` true. Key, menu and loginctl rows: 1 run each, locked by Unity, one password.

## The same packages with `gnome.is_vm=0`, boot 05e92ffd, 14:03Z

| Row | Runs | Result |
|---|---|---|
| panel at 60 s, no input | 1 | idle at 60 s, monitor off by 74 s, locked by Unity by 79 s; a key switches the monitor on, one password opens |
| Super+L, no input for 60 s (issue 215) | 1 | locked; monitor off 21 s after the lock signal; a key switches it on |
| suspend: `sleep-inactive-ac-timeout` set to 120 s for the row (Ubuntu's default is 1200 s) | 1 | the computer suspends by itself 119 s after the last input; woken by a key after 35 s, still locked |

## Unmodified Ubuntu with `gnome.is_vm=0`, restored from the snapshot, boot f60571d8, 14:15Z

| Row | Runs | Result |
|---|---|---|
| panel at 60 s, no input for 132 s | 1 | never idle, not locked, monitor on |
| Super+L, no input for 60 s (issue 215) | 1 | locked; the monitor stays on at 5, 12, 18, 25, 40 and 60 s; one password |
| suspend: delay set to 120 s for the row | 1 | no suspend in 270 s |

## The pair with `gnome.is_vm=0`, installed on the restored unmodified state, boot 478a6a11, 14:26Z

| Row | Runs | Result |
|---|---|---|
| panel at 60 s, no input for 131 s | 1 | idle at 62 s, locked by Unity by 74 s, monitor on to the end |
| Super+L, no input for 60 s (issue 215) | 1 | locked; the monitor stays on to 60 s |
| suspend: delay set to 120 s for the row | 1 | no suspend in 270 s |

## The control with `gnome.is_vm=0`, boot 1a4a519d, 14:37Z

unity-settings-daemon 0ubuntu7~testonly1b, without the idle monitor commits; cinnamon-session ~testonly2 as in the pair. `org.cinnamon.Muffin.IdleMonitor` has no owner.

| Row | Runs | Result |
|---|---|---|
| panel at 60 s, no input for 132 s | 1 | never idle, not locked |
| the same, 156 s | 1 | never idle, not locked |
| Super+L, no input for 60 s | 1 | locked; the monitor stays on |

## The pair with SessionIsActive on top, `gnome.is_vm=0`, second runs, boot b8466eba, 15:09Z

| Row | Runs | Result |
|---|---|---|
| panel at 60 s, no input for 130 s | 1 | idle at 62 s, monitor off at 71 s, locked by Unity by 72 s; a key switches the monitor on, one password opens |
| Super+L, no input for 60 s (issue 215) | 1 | locked; monitor off 14 s after the lock request, on again at a key |
