# UNITY-20261229-010: no notifications after the 500th of a session

Status: built and tested, notify-osd 0.9.35+20.04.20191129-3+unity3
(`e51d97b`), not published.

After 500 notifications in one session there are none any more until the next
login. The bubbles for volume and brightness come from the same program and
are gone too. Somebody who stays logged in for days with a chat or mail
program can get there.

## Cause

notify-osd ends itself once it has numbered 500 notifications and nothing is
on the screen. Its source calls this a temporary work-around for leaked memory
and expects that the next notification starts the program again through D-Bus.

- Debian has not installed the D-Bus activation file since 0.9.32-1 (2012,
  Debian bug 640120). The Ubuntu package 0.9.35+20.04.20191129-3, our base,
  has the same rule, so by reading the same happens there. Not run there.
- The autostart unit of the Unity session has `Restart=no`. An end by a crash
  has the same result.

## Shown on the published +unity2

`gate/published-500.txt`, 2026-12-29: 510 plain notifications in two parts. The
process was gone when looked at 14 s after the last full-screen window had
closed, unit inactive, result success. `notify-send` then said: "The name
org.freedesktop.Notifications was not provided by any .service files". Three
presses of the volume key changed the volume and showed nothing. After
starting the program by hand the same keys showed the bubble
(`gate/pictures/`).

## Change

- `debian/patches/0003-Don-t-quit-after-500-notifications.patch` takes the
  forced end out. Only deletions.
- `debian/patches/0004-Drop-a-bubble-s-animation-handlers-with-the-bubble.patch`:
  a crash seen in the measurement below, on a test build that shows bubbles for
  0.3 s and with 200 changes a second. The core shows it in a handler called by the timer of
  an animation, for a bubble that no longer exists. The handlers are now
  connected with the bubble's life. No test shows this one: it would have to
  flood the program. A person holding the volume keys did not cause the crash on
  the published version (`gate/rows-before.txt`).
- `debian/notify-osd.postinst` is dropped. It ended the running notify-osd at
  every installation and update of the package (`killall`), and nothing
  brought it back: no notifications until the next login.
- A drop-in for the autostart unit: `Restart=on-failure`, one second later, not
  after exit code 1 (the X server is gone). The same as unity-session has for
  its other programs.

`on-failure` and not `always`: the ends with success that are left in `main.c`
mean that another program has the name org.freedesktop.Notifications or takes
it over. Then that one shows the notifications. An end by SIGTERM (`killall
notify-osd`) counts as success too: as before, it is gone until the next login.

gtk-nocsd is loaded into the session's GTK 3 programs. Its helper starts a
crashed program again, without gtk-nocsd, but only once and only if a window
was shown before. With the drop-in the next crash, and one before the first
bubble, are covered too. `ExitType=main` is not set, so the helper keeps its
turn.

Whoever is logged in during the update keeps the old program until the next
login.

## Does the memory grow?

Measured on a build without the forced end in which a bubble is shown for 0.3 s
instead of 10 s; one process, one notification a second (`tests/leak.py`,
`gate/memory/`). Private memory:

| | MB |
|---|---|
| after the start | 7.3 |
| after 100 plain notifications | 28.7 |
| after 2100 plain ones | 30.8 |
| after 1000 more, each with a new 64x64 picture under a name that this version does not read | 32.3 |
| after 500 more with one of four icons | 34.3 |
| after 100 more with 120 words each | 93.0 |
| after 500 of these | 92.0 |

So it does not grow with the number. The row with pictures says nothing about
pictures: they were sent as `image-data`, and this version reads `image_data`
and `icon_data` only. The one step with long texts is not
explained. Not measured: a session of days. By reading, each bubble leaves the
timer object of its fading behind; that is part of the small growth.

In a last series 200 changes of the volume bubble came within a second, because
the test program had no pause. notify-osd crashed then (SIGSEGV); that is the crash of patch 0004.

## Tests

On the test machine, 2026-12-29 (`gate/rows.txt`, `gate/rows-before.txt`,
`gate/published-500.txt`), one run each:

| | +unity2 | +unity3 |
|---|---|---|
| 510 notifications in a session | the process ends, `notify-send` fails | the same process, `notify-send` works |
| update of the package in a running session | the process ends, `notify-send` fails | the old process goes on, bubbles and volume key work |
| the same, from +unity3 to a later test build | - | the same |
| crash before the first bubble | gone until the next login | back after about 1 s |
| crash after a bubble | back once (gtk-nocsd), then gone | back each time, 3 of 3 |
| seven crashes in a row, about 5 s apart | - | back each time |
| ended five times within 10 s | - | systemd gives up; gone until the next login |
| another program has the name, or takes it over | - | notify-osd ends, no loop |
| new login | - | one process, the new one |
| message while locked (light-locker) | - | not on the lock screen, shown after unlocking |
| volume keys held and pressed quickly, three rounds | no crash | not repeated |
| smoke.sh | - | nothing lost; the lists differ by update-notifier, which starts minutes after a login, and by the image loader of a bubble |

The package build runs the unit test `test-held` only.

Not tested: a session of days, Orca, the lock of Unity itself. The crash repaired
by patch 0004 was not made again.
