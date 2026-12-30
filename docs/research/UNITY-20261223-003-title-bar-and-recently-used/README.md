# UNITY-20261223-003: remains in the title bar; applications missing in "Recently used"

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity31. Machine: target-desktop-2, 2026-12-28. State: reproduced; rows done with the first candidate (`fb98bf7c`, a local number) and again, shorter, on 2026-12-30; +unity32 has grown since the first one and carries more tasks (UNITY-20261229-006 among them); final source `c27f26de`; published 2026-12-30, 04:22Z (gate/target-verification.txt).
Origin: two items of the survey of outside patches, by c4pp4
([gentoo-unity7](https://github.com/c4pp4/gentoo-unity7/tree/master/unity-base/unity/files): `redraw-title-bar-when-menus-change`, `redraw-centered-title-when-menus-show-or-hide`,
`fix-recently-used-tracking-for-DBusActivatable-apps`).

## A. Remains of old menus and titles in the title bar

**What a person sees.** With menus in the title bar (a setting), pieces of the title or of earlier menus stay beside the present ones until the window is redrawn for another reason.

**Reproduced** with [menuapp.py](menuapp.py) (GTK 3, six menus, four of them taken away later) in a window 900 wide, one series per theme: [title-bar-before.png](title-bar-before.png) (Yaru).

| Theme | Step | Seen |
|---|---|---|
| Yaru (title centred), session started with it | menus shown instead of the title | the title's right part stays |
| Yaru | title shown instead of the menus | cut title, the menus' right part stays |
| title at the left | four of six menus taken away | the last two stay |

**Cause.** `SlidingLayout` (decorations/) holds title and menus in one place and redraws only its own area.
1. `SetInputItem` replaces the menus and damages nothing; the new, narrower menus leave the rest of the old ones.
2. `Title::SetX` puts a centred title outside the layout's area, so the fade between the two does not redraw it.

**Change.** Both outside patches, as they are: damage before the item is replaced; `Item::Damage` virtual, and the sliding layout damages its items as well.

## B. Applications started over D-Bus are missing in "Recently used"

**What a person sees.** Programs that start over D-Bus (`DBusActivatable=true`; on the machine Sudoku, Mines, Disks, Screenshot, Passwords and Keys) do not come into the Dash's
"Recently used" when started from the Dash or the Launcher.

**Reproduced.**

| Started | From | Signal `Launched` | In zeitgeist's log | In "Recently used" |
|---|---|---|---|---|
| Sudoku | Dash | not watched | no access event | no |
| UXTerm | Dash | not watched | access event | yes |
| Mines, Screenshot | Dash | none | no access event | not looked at |
| XTerm | Dash | sent | access event | not looked at |
| Mines | Launcher | none | not usable: the test itself changed the Launcher's favourites, which writes access events too | not counted |
| Mines, among the favourites beforehand | Launcher | not watched | no access event | not looked at |
| Mines, when it runs already | Dash | not watched | no access event | not looked at |
| XTerm | Launcher | not watched | one access event | not looked at |

**Cause.** GLib sends `org.gtk.gio.DesktopAppInfo.Launched` only for programs it starts as a process (gdesktopappinfo.c, `notify_desktop_launch`), not for those it activates over D-Bus.
zeitgeist-datahub writes its log from that signal.

**One place for all.** Everything Unity starts (Dash, Launcher, devices, file managers) goes through our `CreateAppLaunchContext` (unity-shared/AppLaunchContext.cpp, UNITY-20261212-022). GLib
does emit "launched" on that context for D-Bus programs, with pid 0, and only after the program has answered. Our handler returns there today.

**Change.** At pid 0 the handler sends the access event to zeitgeist itself, with the fields datahub uses, by an asynchronous D-Bus call. Not through `ZeitgeistLog`, as `Application::LogEvent` does: its constructor runs a main loop of its own inside compiz until zeitgeist has answered (the Verifier's note). Entries that are not
shown in menus are left out, as datahub does.

**Why not the outside patch.** It sends the missing signal by hand, from the Dash only.
- The Launcher would stay without.
- bamf listens to the same signal (bamf-control.c): it stores the program under the pid it is given. With pid 0, a window that names no pid would afterwards be taken for the program started last
  (`pid_parent_tree` begins with the window's own pid, bamf-matcher.c). It also marks the program as "starting" after it has already answered. By reading, not run.

**Not covered:** programs started by other programs over D-Bus (a file manager's double click): the same gap in GLib, outside Unity.

**Local change:** no protocol, no ABI, nothing that has to live longer than the handler. No Design Challenger (coordinator, 2026-12-28); a Verifier afterwards.

Questions of the coordinator, answered by reading; the rows are listed below:

- *Twice in the log?* No. For a D-Bus program GLib sends no signal, so datahub sees nothing; when the activation fails GLib does not start a process instead. Pid 0 and a process exclude each other.
- *The same event as an ordinary start?* Yes: interpretation, manifestation, actor (`application://compiz.desktop`), subject and MIME type as datahub's desktop-launch-listener.vala writes them.
- *A person's choice not to record activity?* Kept: zeitgeist's daemon applies its blacklist to every event it is given (extensions/blacklist.vala, `pre_insert_events`), whoever sends it.
- *A start that fails?* Writes nothing: GLib emits "launched" only after the program's answer, otherwise "launch-failed".
- *Files opened with a D-Bus program?* The program is logged, the files are not. An ordinary start does the same: datahub reads the signal's list of files and drops it.

**The survey's patch for zeitgeist** (`skip-launch-events-without-launcher`, c4pp4) is not needed for this change: our event names its actor. It repairs another fault: datahub logs programs started by a program
without a desktop file (cinnamon-session at login) without an actor, and the engine then refuses the whole batch, recently used files included. By reading, not run; a task of its own, in the package zeitgeist.

## Results with the first candidate (`fb98bf7c`)

The code of this task is the same in the final candidate; what came later touches other files.

target2, our published stack of 2026-12-28, +unity31 and then +unity32 by the same scripts (gate/ev.py, ex.py, tb.sh, tb2.sh, shell2.sh). The figures are access events in zeitgeist's own database, not what the Dash shows.
Each row was run once per login. The candidate had two logins, one with Yaru and one with a theme that puts the title at the left.

| Row | +unity31 | +unity32, login 1 | +unity32, login 2 |
|---|---|---|---|
| First start of the session, Mines from the Launcher | 0 | 1 | 1 |
| Mines from the Dash | 0 | 1 | 1 |
| Mines from the Dash when it runs already | 0 | 1 | 1 |
| Sudoku from the Launcher | 0 | 1 | 1 |
| XTerm (an ordinary program) from the Launcher and from the Dash | 1 and 1 | 1 and 1 | 1 and 0 |
| Recording switched off: Mines, XTerm | 0, 0 | 0, 0 | 0, 0 |
| Mines and XTerm excluded: Mines, XTerm; Sudoku beside them | 0, 0; 0 | 0, 0; 1 | 0, 0; 1 |
| Allowed again: Mines | 0 | 1 | 1 |
| zeitgeist stopped: Mines | 0 | 1, zeitgeist was started by the call | 1 |
| zeitgeist cannot start (masked): Mines | 0 | 0, one warning in the journal | 0 |
| zeitgeist back: Mines | 0 | 1 | 1 |

- **One start did not happen:** login 2, the first search for XTerm in the Dash (row "from the Dash"): no window and no event within 9 s, and no picture of it. Repeated six times in the same session: window and one event each time.
  The cause is not known. A program that is not started is a different thing from one that is not logged; the change runs only after a start. Not compared with +unity31, where the row ran once.
- **The first start after a login, looked at again on 2026-12-29** (XTerm from the Dash, 6 times in each of two logins with each version; window and one event every time, 12 of 12 each).
  The first window of a login came after 1.2 and 3.0 s with +unity31 and after 9.0 and 7.5 s with +unity32, every later one after 0.2 s. The host's disk was busy, more so in the +unity32 logins. Answered on 2026-12-30 (below): on a quiet disk there is no such difference.
  By reading, the change has no part in it: XTerm is started as a process, and `OnLaunched` leaves before the new code for every launch with a process number; the title bar change only redraws a larger area.
  The journals of two of these logins show where the time goes. Before the program: the Dash waits for its applications search service, which needs 7 to 8 s from its first call to its answer, with +unity31 and with +unity32; the Return is kept meanwhile, up to 10 s (since +unity23) and the start follows within 0.3 s.
  After it: XTerm itself, in the second +unity32 login about 5 s from the start of its scope to its window (computed, half a second either way).
- The time stored is 0.03 to 0.84 s after the key press, for ordinary programs 0.02 to 0.03 s: ours is written when the program has answered.
- All fields the database view gives are the same for Mines and XTerm: kind, actor, manifestation and type; only the program's address and name differ.
- With zeitgeist stopped or masked the window came as fast as otherwise (0.4 s).
- A D-Bus program that nobody provides: no event.
- "Recently used" shows Mines, XTerm and Sudoku (pictures/after-dash-recent.png). While Mines and XTerm stood in the Launcher they were not in that list.
- The privacy settings were made by the D-Bus calls that the panel makes (read in the source of activity-log-manager 0.9.7). The panel itself was not clicked.

**Title bar.** Before: the last two of six menus stay when four are taken away, in Yaru and with the title at the left; in Yaru a piece of the title stands between them (pictures/before-left.png, before-yaru.png).
With +unity32 nothing remains in Yaru (after-yaru.png) and with the title at the left (after-left.png). A menu hidden, shown again, renamed and made longer in place: nothing remains (after-yaru-in-place.png).
A window closed 0.05, 0.1 and 0.2 s after the pointer came to its title bar: the shell runs on.

**The shell ended and started again.** Ended by TERM it stops cleanly (exit code 0), and unity7.service does not start it again, since it restarts only after a failure; that file is not part of this change. Started by hand: works.
Ended by KILL: the service brings it back within a second. One event each for Mines and XTerm afterwards, both times. smoke.sh before and after: same list. No new crash file, no failed unit of the user.

**Not run:** a file opened from the Dash with a D-Bus program (the test file was not found by the Dash); real hardware.

## Again on 2026-12-30, with +unity32 as it has grown since

Except where the final build is named, the rows ran on two builds before it. Their changes since the first candidate touch neither the title bar nor the start of programs. The source just before the final one (`c27f26de`) differs from it only in debian/changelog, and its programs and libraries are the same byte for byte.

- Title bar, 11 steps (six menus, two left, title, menus shown, title again, one hidden, shown, renamed, made longer): nothing remains, with a centred title in a session started with Yaru, on the final build (pictures/2026-12-30-title-bar-centred.png), and with the title at the left (pictures/2026-12-30-title-bar-left.png).
- Mines and XTerm from the Dash, twice each: one access event each time. XTerm's window after 1.2 and 0.2 s. The window of Mines was not found by the script, so its time is not known.
- Unit tests in our chroot, on this source: settings 7 of 7, password check 6 of 6.
- The first start after a login, on a quiet disk, 5 fresh logins with each version in turn, XTerm from the Dash, from Return to the window (gate/first-start-20261230.txt): +unity31 0.77, 1.52, 0.97, 0.86, 1.03 s; +unity32 1.58, 0.85, 1.00, 0.84, 0.93 s. Started without the Dash: 0.68 to 1.35 s, 5 logins with either version. No difference is seen.
- smoke.sh with the final build against the list of 2026-12-28: the same, except that light-locker was not running (so compiz owns org.gnome.ScreenSaver, unity-settings-daemon owns org.freedesktop.ScreenSaver, and light-locker's entry is missing), and that nemo-desktop is listed with its waiting parent process as well, both from the login.

## Release

Database backup before the repository steps: `~/backups/UNITY-20261223-003-20261230T041247Z`. Snapshot unity-resolute-20261230-u32 on the live unity-resolute-20261230-015; the difference is the eleven packages of unity (gate/snapshot-diff.txt). No new binary names. After the update a person has to log out and in again.

## Tests planned

- Unit: the event for a desktop file (subject, actor; none for a hidden entry, an entry without a name, no entry): `test-app-launch-context`, 4 cases, pass; each of three mutants fails its own case (hidden entry accepted, missing id accepted, wrong kind of event). The first form of the hidden-entry case passed for a wrong reason, which a mutant showed; repaired; the two test programs of the title bar pass as before (42 and 11).
- The title bar change has NO unit test: redrawing goes to compiz' composite screen, which the test program does not have. Tests written for it ended with a segmentation fault and were taken out. The pictures before and after are its test.
- On the machine, before and after: the title bar's steps in Yaru and with the title at the left; Sudoku from the Dash; Mines from the Launcher, among the favourites beforehand; Mines when it runs already.
- On the machine, after: UXTerm is logged once; Mines is logged once; a D-Bus program that cannot start is not logged; with a blacklist entry for everything nothing is logged.

**Not covered.** No unit test reaches the choice between pid 0 and a real pid, or the sending; the rows on the machine do. The package build runs no unit tests; they run in a chroot of ours. Actions of a quicklist are not logged,
before or after (by reading: libindicator starts them from a command line without a desktop file). A menu hidden or renamed in place moves its neighbours without a redraw of their old place, by reading; in the row for it nothing remained.

## Found beside

After a change of the theme in a running session the title bar keeps the old theme's height and title alignment until the next login (seen: Yaru after another theme: 28 pixels and the title at the left; after a new
login 32 pixels and centred). Not part of this task; the survey's item A7 is about a neighbouring cause.
