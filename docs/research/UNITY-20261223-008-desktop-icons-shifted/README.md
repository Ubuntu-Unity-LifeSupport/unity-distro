# UNITY-20261223-008: desktop icons shifted after a login

Status: published 2026-12-29 (unity-session 49.4+unity17, `ae5c8d6`), checked on
target.

Users have seen it now and then; found again on our test machine.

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
| cold, 60 icons, automatic arrangement | 5 of 5 |
| cold, 5 icons, automatic arrangement | 0 of 1 |
| cold, 5 icons, places by hand | 10 of 14 |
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

- In the fifteen wrong cold logins nemo-desktop started between 2.9 s before
  and 1.4 s after compiz, in the five right ones 2.7 to 6.5 s before it. So
  the order alone does not decide it.
- In a wrong login the Launcher was moved to the bottom and back: all icons
  went to their right places. So nemo-desktop follows later changes and only
  misses the one at its start.
- nemo reads the margins when its window is realized
  (`nemo-desktop-icon-grid-view.c`, `realized_callback`), and follows later
  changes of `_NET_WORKAREA`: moving the Launcher in a running session moves
  the icons. How the one at its start gets lost is not known.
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

Going back from 49.4+unity17 to an older version should be done outside the
session, or the session ended soon after: the running session manager still
knows the script by its name, and when it wants to start nemo-desktop again and
the script is gone it can crash (one crash in seven power-offs right after such
a step, 2026-12-29; a defect of its own in cinnamon-session,
UNITY-20261229-008).

Not covered: panels of two monitors that come more than 0.5 s apart; a work
area later than 90 s; a user's own copy of the entry in `~/.config/autostart`.

A fix in nemo was not taken: the cause there is not known, and nemo is not one
of our packages. An outside patch for it exists and was not tested.

## Tests

`tests/wait-cases.sh SCRIPT` runs the script with stand-ins for xprop, xrandr
and nemo-desktop and shortened limits: 8 cases, all as intended.

Run on target, 2026-12-29. Pictures were taken from outside the machine.

- COLD STARTS, alternating (row 1):

  | icons | 49.4+unity17 right | 49.4+unity16 right |
  |---|---|---|
  | 5, places by hand | 7 of 7 | 2 of 7 |
  | 60, automatic arrangement | 3 of 3 | 0 of 3 |

  With +unity17 nemo-desktop itself started 0.8 to 1.7 s after the final work
  area. The area came at most 25 s after the script's start.
  Stacks: the first six pairs with lightdm +unity3 and light-locker +unity7,
  the seventh and the first pair of the 60 with lightdm +unity4, from the
  second pair of the 60 on also light-locker +unity9.
- WORK AREA LATER THAN THE 30 S LIMIT (row 2, `tests/late-area.sh`): compiz
  started 31, 32 and 45 s late by a start delay; warm logins, icons right in 3
  of 3. nemo-desktop's own start was not noted; going by the limit it started
  shortly before the area came, at 31 and 32 s with little margin. This shows that running into the limit did no harm in these
  three, not that it cannot. One more run, a full
  area that stayed for 100 s because compiz was frozen, is left out. The 90 s
  limit rests on the stand-in cases and on reading.
- Row 3: see "Cause", the Launcher moved in a wrong login.
- WARM LOGINS with +unity17 (row 4, `tests/warm-login.sh`): right 9 of 9 looked
  at, 4 with 60 icons and 5 with places by hand; one more was not looked at.
  The script starts nemo-desktop 0.8 to 1.4 s after its own start, 2.6 s in one
  login, where the area came late.
- Row 5, one warm login each: Launcher at the bottom, Launcher hidden, scale 2:
  the offset is right. At scale 2 the places by hand no longer fit the smaller
  desktop and nemo pushes icons together, which is its own doing.
- Row 6: nemo-desktop ended by a signal: back within 6 s, started by the
  session manager without the wait being noticeable. Logout during the wait:
  the script is gone. The session itself ended only after the artificial start
  delay of compiz, the same with +unity16.
- Row 7 (`tests/rows.sh 7`): icons switched off during the wait ends the
  script; switched on again starts it, and nemo-desktop runs once the area is
  there. Off and on afterwards works too.
- Row 8: "show in folder" opens a file window during the wait and after it,
  served by plain nemo both times.
- CHANGED AUTOSTART ENTRY (row 9, `tests/conffile.sh`), `Hidden=true` added to
  the entry in /etc by hand, then the upgrade from +unity16 to +unity17:
  - in a terminal dpkg asks its usual question ("Modified (by you or by a
    script) since installation"); the default, Enter, keeps the own version:
    still `Hidden=true` and the old `Exec`, the new one beside it as
    `.dpkg-dist`;
  - with the answer Y the new version is installed, the icons are switched on
    again, and the own version stays as `.dpkg-old`;
  - without a terminal (`--force-confdef --force-confold`) the own version is
    kept without a question.
  Who keeps an own version does not get the wait. An unchanged entry is
  replaced without a question (seen at each change to +unity17).
- Row 10: the VM has one output. One screen divided into two logical monitors
  (`xrandr --setmonitor` before the session): the left one, with Launcher and
  panel, is right; the right half is not redrawn in that setup and says
  nothing. Two real monitors: not tested.
- Row 11, `scripts/smoke.sh` with +unity17 against the morning (`gate/`): one
  line more, "nemo-desktop" beside "/usr/bin/nemo-desktop". It is one process
  in both versions, called by its short name now; the second name is a helper
  of gtk-nocsd that runs with +unity16 too.

Records: `gate/rows.txt` has the twenty alternating cold starts, the late work
area and rows 6 (logout), 7, 8 and 9. For rows 3, 4, 5 and 10, the restart in
row 6 and the logins of the morning in "How often" there is only this card.
