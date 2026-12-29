# UNITY-20261229-001: no wallpaper after some logins

Found while counting desktop icons for UNITY-20261223-008.

## What a person sees

After a login the desktop is black and the Launcher has its default dark red
instead of the colour taken from the wallpaper. Icons, panel and Launcher work.
Within the 25 seconds one such session was watched, the wallpaper did not come.

This is not the fault of `research/login-gvfs-race/`: there the icons were
missing too, and everything came back after two minutes.

## Cause

In the Unity session `show-desktop-icons` is true, so the background plugin of
unity-settings-daemon does not draw at its start. It waits for the signal
`SessionRunning` of the session manager, which is sent once. The daemon is
started by systemd, and the session manager does not wait for it.

The daemon subscribes to the session manager's signals when it takes its bus
name, and then loads the plugins in one go. A signal that comes during the
loading waits in the queue and reaches the plugin. One that was sent before
the subscription is lost, and then the plugin does not draw.

In a black session the root window had no `_XROOTPMAP_ID` at all, and the
session manager answered `IsSessionRunning` with true.

No other plugin of the daemon waits for this signal.

## How often, published +unity20

Warm logins on target-desktop, one monitor; the last row from a powered-off
machine, with a busy disk.

| Login | Without wallpaper |
|---|---|
| test user, no process left from before | 0 of 30 (20 of them with a listener on the session bus) |
| test user, out and in again at once | 0 of 11 (in the first the user services had ended already) |
| user with an ssh session open, whose user services stay alive | 6 of 15 (3 of them with a listener: 2) |
| cold start with autologin, nobody logged in by ssh before | 0 of 5 |

Withdrawn: a first note gave ordinary logins "a margin of one or two tenths of
a second", measured against the moment the daemon takes its bus name. In the
row of 20 the signal came up to 0.15 s before the name and the wallpaper was
there, so the name does not mark the moment the plugin listens. No margin is
known.

Not explained: in 7 of those 20 logins the signal came before the name, and by
the reading above it should have been lost. The daemon has a second way to
draw, the handler for a change of the `draw-background` key. The message
`setup_bg: assertion 'manager->priv->bg == NULL' failed` is seen at some
logins, on the published version too, and says that the plugin was set up
twice; what caused it is not known. In five more logins with a watch on dconf
nobody wrote the key, and the message did not appear. A guess of the
verifier: dconf reports "everything may have changed" when the database was
written to while a watch was being set up; that would call the handler without
a write to the key. Not checked in dconf's source.

## Repair

After it has connected to the signal the plugin asks once, asynchronously,
`IsSessionRunning`. Whichever comes first, the signal or the answer "true",
draws; the other is ignored. If the question fails there is a warning and the
signal still counts. The question is cancelled when the plugin stops.

mate-settings-daemon draws at its start and does not wait. That was not taken:
the waiting is there so as not to draw before a file manager that draws the
desktop itself.

## Rows with the repair

Test package +unity20+testonly8 (package commit a8be050), and the release
build +unity21 (4c4c95a) where it is named; target-desktop.

| Row | Result |
|---|---|
| user with an ssh session open | wallpaper 14 of 14 (before: 9 of 15) |
| out and in again at once | 10 of 10 with the user services still alive, and 2 of 2 where they had ended |
| no process left from before | 5 of 5 |
| the release build +unity21, user with an ssh session open | 6 of 6 |
| the release build +unity21, cold start with autologin | 5 of 5 |
| order on the bus, six more logins with a listener | wallpaper 6 of 6. Five times the signal came before the question and the answer was "true"; once the answer was "false" and the signal came 0.25 s later |
| how it is drawn | as before: the picture once, then one fade, 1.4 to 1.9 s together. One login of 14 drew the picture twice before the fade, with the assertion message named above |
| wallpaper changed in the settings and back | drawn, seen in a picture of the screen |
| monitor size 1280x800 to 1024x768 and back | drawn at each change |
| `scripts/smoke.sh` before and after | identical |

One login of the row "out and in" was void: the script typed the password
before the login screen was ready, the login failed, and there was no session.
It is not in the counts.
