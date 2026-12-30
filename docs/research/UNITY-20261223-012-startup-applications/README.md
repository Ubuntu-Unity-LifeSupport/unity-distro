# UNITY-20261223-012: a page "Startup Applications" in System Settings

Status: published 2026-12-30. unity-control-center
15.04.0+23.04.20230220-0ubuntu13+unity7 (`13579b7`).

There was no place in Unity to see or change what starts at login. The page
lists it, with a switch for each entry; "+" adds an installed program or a
command, "–" removes and the pencil edits one's own entries.

## What it writes

Only files in `~/.config/autostart`, never through a link.

| Action | File |
|---|---|
| Switch off an entry of the system | a small file of the same name: `Hidden=true` and the mark `X-Unity-Autostart-Off=true` |
| Switch it on again | that file is removed |
| Switch off one's own | the line `Hidden=true` in it |
| Add a program | a copy of its desktop file, without the keys that hide it |
| Add a command | a new file; one with a pipe sign, `;`, `$` and the like runs with `sh -c` |
| Remove one's own | the file goes to the waste bin |

The small file is no copy of the entry: a copy would grow old when the package
is updated. Both programs that start entries in our session (systemd and
cinnamon-session) obey it. Other lines and comments in a file stay.

## What is listed

- One's own entries, always, also those whose program is not installed.
- Entries of the system that start in Unity.
- Parts of the desktop (screen lock, password questions, notifications, network
  icon, ...) only while they are off, with a reason. How many are left out is
  said below the list. The table is in `startup-entries.c`; an entry can also
  name itself with `X-Unity-Autostart-Protected=true`.

## Limits

- Changes count from the next login, and in other desktops of the same user too.
- An entry with only `X-GNOME-Autostart-enabled=false` is shown as off. In our
  session it does not start (one login); in another desktop it may.
- An entry `env NAME=value program` counts as installed as long as `env` is
  there, whether or not the program is.
- The program of a new command can't have a percent sign in its path: systemd
  makes no unit for it.
- The condition of an entry (`AutostartCondition`) is not looked at: an entry
  whose condition is false is shown as on.
- A link in `~/.config/autostart` becomes a file at the first change and no
  longer follows its target.
- A command with `$` or a backtick is started by cinnamon-session, not by
  systemd (`X-systemd-skip=true`): systemd keeps a backslash before these signs
  ([issue 36044](https://github.com/systemd/systemd/issues/36044),
  [pull request 45700](https://github.com/systemd/systemd/pull/45700)). A desktop
  that starts its entries only through systemd does not start such a command.
- After `systemctl --user daemon-reload` a program that runs and whose entry is
  off goes on until the session ends.
- When a command is changed, `%U` and the like stay field codes only as words of
  their own.
- At scale 2 on a screen of 800 lines the buttons below the list are outside the
  screen.
- An entry only in `/etc/xdg/xdg-unity/autostart` is seen by the page and by
  cinnamon-session, by reading not by systemd. There is none today.

## Code

`panels/startup/`: `startup-entries.c` (reading, the rule, writing; GLib only),
`cc-startup-panel.c` (the page), `test-startup-entries.c` (12 groups, run by
`debian/rules` at build time). Nothing in the shell of System Settings changes.

`update_dialog()` returns while its dialog is being destroyed: a precaution, by
reading.

## Tests

`gate/target-test.txt`; records in `gate/rows.txt` and `gate/pictures/`.
