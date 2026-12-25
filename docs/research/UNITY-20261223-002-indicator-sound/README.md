# UNITY-20261223-002: sound indicator, three small defects fixed, two proposals not taken

Package: indicator-sound 12.10.2+18.10.20180612-0ubuntu7+unity2 (on the
published +unity1). The five points come from a survey of fixes that others
proposed for Unity 7 and nobody merged; all five were described in the Gentoo
overlay c4pp4/gentoo-unity7 (directory
`unity-indicators/indicator-sound/files`, author c4pp4, 2025-07-01 and
2026-10-22/25). Each was first looked for in our published version on the
test machine (VirtualBox, the fully published stack, 2026-12-25).

None of the five is fixed in the places read: Ubuntu's later uploads (0ubuntu8,
0ubuntu9 rebuilds; 0ubuntu10 in 26.10 repairs the build, which is our
+unity1) do not touch them, and the Ayatana fork
(AyatanaIndicators/ayatana-indicator-sound, read at 083efc9) has the same
code in all five places. Launchpad #1663906 (Confirmed, 2017) describes the
playlists symptom; it has no fix. Not searched: Ayatana's issues and pull
requests, and Lomiri's tree (its repository was not reached).

The overlay's patches were read to learn of the defects. Our changes were
written against the upstream source. For the playlists defect the correction
is the replacement of one identifier and has exactly one form, so that line is
the same as in the overlay's patch; the project's owner agreed to take it on
2026-12-25 (recorded by the coordinator; there is no file for it here). The
other two change the same place with the same idea in different code: the
object's `app-icon` property instead of a declared C function, and a
comparison with the section's own position constant instead of the number 3.

The package's own test suite is not built: `CMakeLists.txt` has had
`enable_testing()` and `tests/` commented out since 0ubuntu7, and the build
log shows `dh_auto_test` doing nothing. The evidence here is rows on the test
machine before and after. Scripts: `tests/`; raw output: `raw/`.

## 1. The volume bubble of the indicator had no icon and was not visible

Turning the mouse wheel over the sound icon in the panel changes the volume
and should show the volume bubble. With libnotify 0.8.8 the indicator sent
the bubble without any icon, and notify-osd draws a bubble that has a value
bar but no icon as a thin line under the panel: the user saw no bubble. The
bubble of the volume keys was not examined here.

Cause: libnotify 0.8.8 sends the icon given to `update()` as an image hint,
and sends an application icon only if one was set. `InfoNotification.show()`
calls `update()` and then `clear_hints()`, which removes the image hint again.

Change (commit 8002628): after `update()`, the same icon name is set as the
notification's application icon (its `app-icon` property). notify-osd takes
image data, an image path, and then the application icon.

| Step through the indicator's "scroll" action | +unity1: app_icon sent | +unity2: app_icon sent |
|---|---|---|
| from 10%, one step up | "" | audio-volume-low |
| from 50%, one step up | "" | audio-volume-medium |
| from 90%, one step up | "" | audio-volume-high |
| from 3%, one step down (volume 0) | "" | audio-volume-muted |

Pictures of the bubble at the four steps: `raw/bubble-before-i3-*.png` (a
thin line each time) and `raw/bubble-after-i4-*.png` (icon and bar each
time). `raw/bubble-notify-send-app-icon.png` is an ordinary bubble sent with
`notify-send -h string:x-canonical-private-synchronous:true -h int:value:50
-n audio-volume-high Volume ""`: the same hints as the indicator's, the icon
given as the application icon only (the command's output on the bus was not
kept).

Not changed: the microphone has no bubble in the code. The "volume too high"
warning needs a notification service with buttons ("actions"), which
notify-osd is not, so it cannot appear on our stack (read in the code of both
packages, not measured).

## 2. The menu did not follow a player's playlists

A player that offers playlists gets a "Choose Playlist" submenu. The handler
for changes of the player's PlaylistCount was connected to the proxy of the
player interface instead of the proxy of the playlists interface; a proxy
reports changes of its own interface only, so the submenu kept the lists the
player had when it started.

Change (commit 2ca87ca): the handler is connected to the playlists proxy.

Shown with a small ordinary MPRIS test player (`tests/testplayer.py`) that
announces its PlaylistCount as the specification says:

| The player | +unity1: lists in the menu | +unity2 |
|---|---|---|
| runs with 2 lists | 2 | 2 |
| announces 3, then 4 | 2, 2 | 3, 4 |
| announces 0 | 2 | 0, submenu gone |
| quits, starts again with 2, announces 3 (twice) | 0, 2, 2 | 0, 2, 3 |

Limits: a list that is renamed while the count stays the same is still not
followed. With Rhythmbox the submenu and its four lists are shown; a change
of Rhythmbox's lists while it runs was not tested (the fix was shown with the
test player only).

## 3. A failed assertion in the journal when a second player starts

When a player starts while another listed player, which is not running,
still has its playback item in the menu (the last player used, after a
login), the indicator removed that player's playlist item and playback item
without looking whether the section has a playlist item. Most sections have
none, and GLib logged `g_menu_remove: assertion '0 <= position && ...'
failed`. The menu itself was right before and after. The line was in the
test machine's journal once before this task's rows
(`raw/slow-stop-and-assert.txt`, second part; what was done in that session
is not known).

Change (commit d76c41c): the playlist item is removed only if the section is
long enough to have one.

Row (`tests/assert2.sh`): VLC runs and is stopped, the indicator is
restarted, the test player starts. +unity1: the assertion line 0.28 s after
the player's start (`raw/assert-before-d2.txt`). +unity2: three runs, no
line, the same menu dumps (`raw/assert-after.txt`). A second order of steps
(`tests/assert.sh`: test player, then Rhythmbox, then both quit) gave no line
before or after; the code suggests one could appear there, and why it did not
was not established.

## Not taken

**Exit without clean-up on SIGTERM (slow logout).** Not there in our stack.
The indicator does make two synchronous calls to the notification service
when it exits, but nothing on our system lets the bus start an owner of
`org.freedesktop.Notifications` (our notify-osd package does not ship the
D-Bus service file; `raw/activatable.txt`), so a call to the name after
notify-osd has gone fails at once. Measured: all 370 stops of the unit in
the test machine's journal since 2026-12-01 (session ends and test restarts
together): median 0.29 s, none over 20 s, one of 9.7 s in a session end
where the kernel's OOM killer was at work (`raw/stoptimes-target.txt`,
`raw/slow-stop-and-assert.txt`). Thirteen logout rows on +unity1
(five plain, five after a bubble, three with the bubble on screen): the unit
stopped in 0.09 to 0.55 s. If a notification service that the bus can start
is ever installed, this has to be measured again. Not covered: a
notification service that is running but does not answer.

**Players without a desktop file.** A player id in the
`interested-media-players` key whose desktop file is gone is not shown in the
menu. The indicator logs one "unable to find application" warning at each
start and leaves the entry in the key (`raw/removed-player.txt`, three
restarts); by the code the key is rewritten the next time a player is added
or removed. Nothing a user sees; left as it is.

## The build and the test machine

- Built from e1e957d (three commits and the changelog on 338d8fd); binaries
  indicator-sound and indicator-sound-dbgsym. A first build ran across a
  pause of the host and was discarded.
- Smoke check on +unity1 before and on +unity2 after: equal
  (`raw/smoke-before.txt`; `raw/smoke-after-unity2.txt`, whose first line
  has the time, the installed version and the session's age). An earlier
  one, `raw/smoke-after.txt`, was taken about 40 s after a login and lacks
  update-notifier, whose autostart file has a delay of 60 s.
- Logout rows on +unity2: five (`raw/rows-after.txt`, version not printed;
  taken between the installation and the way back) and three that print the
  installed version (`raw/rows-after-versioned.txt`): the unit stopped in
  0.07 to 0.44 s. The rows on +unity1 (`raw/rows-series1.txt`,
  `raw/rows-onscreen.txt`) do not print the version either; they were taken
  before the first build existed.
- The way back to +unity1 from the repository and forward again, with the
  bubble's icon read after each step: "", audio-volume-high, ""
  (`raw/back-forward.txt`).
- Not tested: real hardware, other outputs than the VM's speakers
  (headphones, Bluetooth, HDMI use the same icon names in the code), the
  greeter's sound indicator.
- After the last smoke check (14:05Z) the test machine was returned to the published +unity1 from the repository (stack comparison: 59 packages, 0 differ).
