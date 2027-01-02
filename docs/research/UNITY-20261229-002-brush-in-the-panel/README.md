# UNITY-20261229-002: the brush goes missing from the panel

unity-indicator-appearance puts a brush into the panel: light/dark, colours, hide the launcher. Two faults of Ubuntu's 1.2build1, both repaired in 1.2build1+unity1.

## 1. It stays hidden after trying another look
A person changes the theme of the windows and of the icons to something else and goes back to Yaru, windows first, icons second: the brush does not return until the windows' theme changes once more (`raw/brush1.txt`); by reading, a new login brings it back too, because the program looks once when it starts.

Cause: the program shows itself only if both themes begin with "Yaru", but looks only at `changed::gtk-theme`. Repair: look at `changed::icon-theme` too, one line.

Measured before the repair (test machine, 2 January 2027, unity +unity35 as a test package, everything else as published; `tests/brush.py`, `raw/brush1.txt`; status of the item on the bus and the list of the panel service):

| Row | Result |
|---|---|
| A: 20 changes light/dark of both themes, as the program's own menu does it | there, 20 of 20 |
| B: 20 changes of the icons alone, 0.2 s apart (Adwaita, Yaru-dark) | there at the end |
| C: back with the windows first, the icons second | hidden, 3 of 3, also 20 s later |
| D: back with the icons first, the windows second | there, 1 of 1 |

## 2. Nobody starts it again after a crash
Its autostart entry asks for `X-GNOME-AutoRestart`, and unity-session has a drop-in for its systemd unit. But because of `X-GNOME-Autostart-Delay=2` the session manager starts it instead of systemd, and restarts nothing that is not a session client (UNITY-20261229-011). Measured
on 30 December 2026: ended by a signal of the tester, nobody started it again in 40 s, once (`raw/crash-before.txt`). Repair: take the line with the delay out. Why it was there is not written anywhere; the changelog of 1.2 says only "Initial release".

Tried with a copy of the entry without the line in the test user's `~/.config/autostart` (not with a package):

| Row | Result | Raw |
|---|---|---|
| the program killed (SIGKILL by the tester) | back after 1.1 and 1.2 s, 2 of 2, in the panel | `raw/back2.txt` |
| its child, the helper of gtk-nocsd, killed | not started again, 2 of 2; not needed, the brush stays | `raw/back2.txt` |
| end of the session | ends with status 1 when the X server goes, not started again (the drop-in does not restart after status 1), once | `raw/back2.txt` |
| cold start of the machine | there 3 of 3, 3 to 5 s after the panel service was seen, and 25 s later | `raw/cold-starts.txt` |

`raw/back2.txt` calls the program itself "wrapper" and the helper "child".

## To know
- "After a crash" means the end by a signal. If the program ends with status 1, as Python does after an error it does not catch, it is not started again; our drop-in leaves that status out because programs end with it when the X server goes. Nobody started it again before either.
- A program that dies by a signal again and again is stopped by systemd's limit if it dies at once; if it lives for some seconds each time, it is started without end. Not run.
- The repair works from the next login on: the upgrade leaves the running program alone.
- Whoever has a full copy of the old entry in `~/.config/autostart` keeps the delay, and with it no restart.
- The autostart entry is a configuration file in /etc: whoever has changed it is asked by dpkg at the upgrade.
- With another theme than Yaru the brush hides, as it is meant to.

## Rows with the package
unity-indicator-appearance 1.2build1+unity1, source `0a4ec11`, built with sbuild (`build-gate/`). Test machine with the published stack (60 of 60 packages of ours as published, `raw/stack.txt`, a tool outside this repository, read after the rows; the rows before the repair had unity +unity35 as a test package, which has nothing to do with this program), 2 January 2027, 02:49Z to 03:03Z; the rows with the panel, the page's own file and the fresh login 03:09Z to 03:14Z. `tests/pkgrows.sh`, `raw/package-rows.txt`.

| Row | Result |
|---|---|
| The .deb against Ubuntu's | the two lines, changelog, version; names and modes the same (`raw/deb-against-ubuntu.txt`) |
| Upgrade inside a session | 1 upgraded, 0 removed; the running program goes on, one process, the brush is there |
| New login | started by systemd, one process, the brush is there; the installed program is the one in the .deb |
| A, B, D as above | there, 20 of 20; there; there |
| C: back with the windows first, the icons second | there, 3 of 3 (before: hidden, 3 of 3) |
| The icons alone changed to another theme | hides at once, as it is meant to; before it stayed |
| Killed (SIGKILL by the tester) | back after 1.3 and 1.4 s, 2 of 2, in the panel |
| Switched off by the person: the small file that the page Startup Applications writes, and a full copy with `Hidden=true` | not started at the next login, both; switched on again: there (`raw/switched-off-by-the-page.txt`, `raw/package-rows.txt`) |
| The panel service restarted, twice; the shell restarted, once | the same process, the brush is there at the first look, 1 to 2 s later (`raw/panel-and-shell-restarted.txt`) |
| Back to 1.2build1 and forward again | nothing removed, the configuration file follows both ways, `dpkg -V` silent (`raw/back-and-forward.txt`) |
| Programs of the session (`scripts/smoke.sh`), before and after a fresh login with both new packages | the same, update-notifier too; only the unit of the brush runs now ("skipped" before), and helpers that load pictures were there at that moment (`raw/programs-before.txt`, `raw/programs-after-a-login.txt`; `raw/programs-after.txt` is an earlier look, after the rows of the other package had ended update-notifier) |

Not run: a cold start with the package (three with the copy of the entry, above); other desktops (the entry has OnlyShowIn=Unity, unchanged).
