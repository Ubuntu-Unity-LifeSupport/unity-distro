# UNITY-20261223-012: verifier's report on unity-control-center +unity7 (`13579b7`)

Verdict: PASS

Third pass, 2026-12-30: only the two lines of `gate/target-test.txt` that held the second pass, and the words changed for them; source and build are the same (`13579b7`, the .deb has the same sha256).
The first pass was on `eec71af`. RAN marks what I ran on builder; there is no GTK here, so `cc-startup-panel.c` is by reading. No command was refused.

## What held the PASS, now settled

1. **Firefox, 0 processes at login 3.** The implementer says it was switched off by a click that was not written down; `rows.txt` part 3 says so now. That click can't be checked afterwards, the
   repetition can (part 9, same package): added by the page, no Hidden line in its file, a login: 11 processes; switched off by the page, one Hidden line, a login: 0. The line of the table is right.
2. **software-properties.** `software-properties.png`: its window "Программы и обновления" is open over the overview, after 10 s. With it all 22 pages are shown.

## The code since `eec71af`

- `update_rows()`: no fault found.
  - Freed entries: file names are unique, and rows whose file is not listed go first. After step i the rows 0 to i belong to the new entries 0 to i; every other old row is met later, kept with the new
    pointer (row and switch) or destroyed. So no row points at an old entry when `reload()` frees them. `selected` and `focused` are old entries, still alive during the call.
  - An entry that moves: its new row is put in before the old one is destroyed. An entry that moves down makes the rows between anew; right, only more work.
  - Selection: the new row is selected before the old one goes, so destroying the old one does not clear it. The buttons are set again at the end of `reload()`.
  - A row destroyed while its switch has the focus: the focus goes to the new row, then to its switch. A row that is gone: to the next row, not to its switch.
  - The adjustment is there from the first call on (the list is in the viewport before `reload()`), and a value beyond a shorter list is cut by GTK. `list-keeps-its-place.png` shows it.
- Field codes as whole words: right; my command of the first pass keeps `%F` and `%k`, and the unit test has it. One's own comment wins: right.
- `set_exec()`: sets X-systemd-skip for `$` and a backtick, takes HiddenUnderSystemd out (both together start nothing), and takes its own line out again. `tests/dollar.txt` shows the need: without the
  line the entry with `$HOME` did not run. On the package, `zz dollar` ran through the session manager and later, without `$`, without the line.
- RAN: the 12 groups of the unit test with address and undefined-behaviour sanitizers and the leak check: all pass. `msgfmt -c` clean for ru and uk.

## The build

The manifest names `13579b7` and its tree `1190440`. The log and all 10 artifacts have the sha256 of the manifest; both hashes in `target-test.txt` are those of the .deb files. The source tar equals the
commit (RAN). Log: "PASS: test-startup-entries", 1 of 1. Against the published +unity6: the same package names, dbgsym too; two new files (`libstartup.so`, `unity-startup-panel.desktop`); dependencies
the same but for the version; maintainer scripts the same.

## The card against the records

- `target-test.txt`: every other line is borne out. Delay 17 s at each of three logins; the three programs of the system 0, then back, update-notifier among them (started by the session manager);
  nm-applet 0, then running; the lock with all five off (LockedHint=yes); `$USER` and `$(date ...)`; the tool in `~/.local/bin` with "a b"; the waste bin; Cancel and Delete; keyboard; Dash; Orca's
  "не нажато", "нажато"; `smoke-before.txt` and `smoke-after.txt` equal; 59 packages, 0 differ.
- README: right, `daemon-reload` too (LoadState=not-found, ActiveState=active). The numbers of the two systemd links were not checked (no network).
- `docs/PATCHES.md`, the new row: right as to version, commit, base and status.

## My points of the first pass

| Point | State |
|---|---|
| 1 pages | done: Keyboard, Printing and software-properties shown |
| 2 owed rows | done: lock with everything off, protected entry, daemon-reload, `~/.local/bin`, Ukrainian. A command added in the page and with a delay: not run, named under NOT TESTED |
| 3 cinnamon-session | done (update-notifier) |
| 4 "greyed", 5 field codes, 7 comment | done |
| 6 test build | done; the two dialogs at once are named as not on this build |
| 8 limits, 9 table, 10 `inst.sh`, 11 unit tests, 12 wording | done |

## For the next version, holds nothing

- `target-test.txt`: "Escape keeps" and "no file changed" rest on a picture and on file names; no contents or list after Escape are recorded.
- A quoted code (`"%u"`) in a command changed to a shell command stays as text and reaches the program as `%u`.
- After a change of the name by which the entry moves far, the list keeps its place and the entry can be out of sight; the same for one just added.
- `crit.sh` still calls itself a script for the prototype.
