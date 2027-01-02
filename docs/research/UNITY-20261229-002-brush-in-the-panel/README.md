# UNITY-20261229-002: the brush goes missing from the panel

unity-indicator-appearance puts a brush into the panel: light/dark, colours, hide the launcher. Two faults of Ubuntu's 1.2build1, both repaired in 1.2build1+unity1.

## 1. It stays hidden after trying another look
A person changes the theme of the windows and of the icons to something else and goes back to Yaru, windows first, icons second: the brush does not return until the windows' theme changes once more or until the next login.

Cause: the program shows itself only if both themes begin with "Yaru", but looks only at `changed::gtk-theme`. Repair: look at `changed::icon-theme` too, one line.

Measured before the repair (test machine, 2 January 2027, unity +unity35 as a test package, everything else as published; `tests/brush.py`, `raw/brush1.txt`; status of the item on the bus and the list of the panel service):

| Row | Result |
|---|---|
| A: 20 changes light/dark of both themes, as the program's own menu does it | there, 20 of 20 |
| B: 20 changes of the icons alone, 0.2 s apart (Adwaita, Yaru-dark) | there at the end |
| C: back with the windows first, the icons second | hidden, 3 of 3, also 20 s later |
| D: back with the icons first, the windows second | there, 1 of 1 |

## 2. Nobody starts it again after a crash
Its autostart entry asks for `X-GNOME-AutoRestart`, and unity-session has a drop-in for its systemd unit. But because of `X-GNOME-Autostart-Delay=2` the session manager starts it instead of systemd, and restarts nothing that is not a session client (UNITY-20261229-011). Repair: take the
line with the delay out. Why it was there is not written anywhere; the changelog of 1.2 says only "Initial release".

Tried with a copy of the entry without the line in the test user's `~/.config/autostart` (not with a package):

| Row | Result | Raw |
|---|---|---|
| the program killed (SIGKILL by the tester) | back after 1.1 and 1.2 s, 2 of 2, in the panel | `raw/back2.txt` |
| its child, the helper of gtk-nocsd, killed | not started again, 2 of 2; not needed, the brush stays | `raw/back2.txt` |
| end of the session | ends with status 1 when the X server goes, not started again | `raw/back2.txt` |
| cold start of the machine | there 3 of 3, 3 to 5 s after the panel service was seen, and 25 s later | `raw/cold-starts.txt` |

`raw/back2.txt` calls the program itself "wrapper" and the helper "child".

## To know
- The autostart entry is a configuration file in /etc: whoever has changed it is asked by dpkg at the upgrade.
- With another theme than Yaru the brush hides, as it is meant to.

## Rows with the package
Not run yet. Planned: rows A to D; the program killed twice; one cold start; upgrade from 1.2build1 and the way back; programs of the session before and after.
