# UNITY-20261223-008: desktop icons shifted after a login

Status: change written (unity-session 49.4+unity17, `1ae9c94`), not built, not
published. The rows below marked "owed" decide it.

Reported outside as "icons behind the Launcher at login, sometimes".

## What a person sees

After a login all desktop icons stand too far to the left and too high, by the
size of the Launcher and the panel (65 and 30 pixels at the default size). With
places chosen by hand the left column is partly behind the Launcher; with the
automatic arrangement, the default, the top row is partly under the panel. It
stayed so as long as such sessions were watched (up to half a minute).

## How often

Published stack, target-desktop, one monitor, 1280x800, 2026-12-29.

| Login | Wrong |
|---|---|
| cold, 60 icons, automatic arrangement | 2 of 2 |
| cold, 5 icons, automatic arrangement | 0 of 1 |
| cold, 5 icons, places by hand | 5 of 7 |
| warm, 8 or 60 icons, automatic, Launcher left or at the bottom | 0 of 9 |
| warm, places by hand | 1 of 5 |

"Cold" is a start from power-off with a busy disk; the desktop came after 2 to
3 minutes. On a fast disk it was not measured. Five of the cold logins ran
with unity-settings-daemon +unity21, which does not touch this.

## Is anything lost?

Nothing by itself. With the automatic arrangement nemo stores the wrong places
and the next good login puts them right. Places by hand stay stored as they
were. An icon dragged while all are shifted is stored without the offset and
stands 65 to the right and 30 below at the next good login; the others are not
touched.

## Cause

Not found to the end.

- In all seven wrong cold logins nemo-desktop started between 1.6 s before and
  1.4 s after compiz, in the three right ones 5.1 to 6.5 s before it. The work
  area was set 8 to 34 s after nemo-desktop's start (eight logins with times).
- nemo reads the margins when its window is realized
  (`nemo-desktop-icon-grid-view.c`, `realized_callback`), and follows later
  changes of `_NET_WORKAREA`: moving the Launcher in a running session moves
  the icons. A lost event at its start is a guess.
- Started when the work area was right, nemo-desktop placed the icons right in
  3 of 3; by reading it has to.
- compiz ended and restarted in a session does not shift the icons (one try).

## Change

`nemo-unity-autostart.desktop` of unity-session runs
`/usr/libexec/unity-session-nemo-desktop`. It waits until
`_GTK_WORKAREAS_D0` is the same in two readings 0.5 s apart and the area of
some monitor is smaller than the monitor, and then executes `nemo-desktop`.
Limits, by the clock: 30 s without any work area (no window manager), 90 s if
nothing is reserved.

- A hidden Launcher is no problem: the panel alone makes the area smaller.
- Scale 2: compiz and xrandr both use real pixels (130,60,1150,740 against
  1280x800).
- cinnamon-session starts the entry, in its last phase and by a timer; nothing
  waits for it. The systemd unit generated from it is skipped in Unity.
  So it is cinnamon-session that brings back a nemo-desktop that was ended by
  a signal: the new process was its child (seen once; a second end within the
  same minute was not followed by a restart). The restart drop-in that
  `debian/rules` installs for the unit of this entry has no effect in Unity;
  only a remark, not changed here.
- `org.freedesktop.FileManager1` ("show in folder") is served by plain nemo
  until nemo-desktop is there, by reading.

Not covered: panels of two monitors that come more than 0.5 s apart; a work
area later than 90 s; a user's own copy of the entry in `~/.config/autostart`.

A fix in nemo was not taken: the cause there is not known, and nemo is not one
of our packages. An outside patch for it exists and was not tested.

## Tests

`tests/wait-cases.sh SCRIPT` runs the script with stand-ins for xprop, xrandr
and nemo-desktop and shortened limits: 8 cases, all as intended.

Owed on target:

1. cold starts, places by hand, 7 with the change and 7 without, alternating;
   60 icons automatic, 3 with it; script start and end, time of the work area
2. the work area later than the limit
3. without the change, a wrong login: the Launcher moved in it
4. warm logins, both arrangements, 5 each; time from the panel to the icons
5. Launcher at the bottom, hidden, scale 2
6. nemo-desktop ended by a signal; logout during the wait
7. desktop icons switched off during the wait and on again
8. "show in folder" during and after the wait
9. upgrade with an unchanged and with a changed autostart entry, and what dpkg
   asks
10. two monitors as far as the VM allows
11. smoke.sh before and after
