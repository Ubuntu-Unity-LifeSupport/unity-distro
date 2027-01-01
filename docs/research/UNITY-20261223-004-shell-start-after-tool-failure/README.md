# UNITY-20261223-004, part 1: a login without a desktop when a profile tool fails

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity33. Machine: target-desktop-2. Source: `830324c7` (this change: `4e7b042f`), on the published +unity32 `c27f26de`. Published 2027-01-01.
Origin: item A10 of the survey of outside patches (UNITY-20261222-012): startup tools of compiz and Unity that can crash.

## What a person sees
One enters the right password and is back at the login screen some seconds later, at every login, as long as the tool fails. Shown on 2027-01-01 with the published +unity32: after an automatic login the login screen stood there, and a login by password was ended after 5.5 s with the login screen back (rows/rows-20270101.txt).

## Cause
unity7.service runs `compiz-profile-selector` before it starts the shell (ExecStartPre). The script has `set -e`, and its last two lines call two small programs: `compiz-config-profile-setter`, which picks the profile for full or low graphics, and `unity-active-plugins-safety-check`. If one of them ends with an error or a crash, the script ends too and systemd takes the start for failed. unity-session.target needs unity7.service, so it fails as well, and the session ends as a logout (journal of the rows: "Control process exited" for unity7.service, then "Dependency failed for unity-session.target", then the end of the session within one to two seconds). Normally neither program is needed for a usable desktop.

How often this happens to people is not known. The survey names a wrong call in one of these programs that can end in a crash; the crash was not shown here.

## Change
tools/compiz-profile-selector.in, 14 lines: a failed tool is run once more, then the script goes on and says so on stderr (the journal shows it). When it is not known that the session is open, the script ends as before.

## Rows, 2026-12-29 and 2026-12-30
Each row is a fresh boot with the published packages of that day and a test build of +unity32. The script and stand-ins for the two tools were put in by a drop-in (rows/put.sh); the script was the one of `4e7b042f`, but for the paths of the tools. A stand-in fails always, fails the first time only, or ends itself by a signal. The desktop counts as there when Unity answers on the bus (rows/rows-20261229.txt). In the three rows without a desktop under the published script the stand-ins' own counters read 0, because they were kept in the user's runtime directory, which went away with the session; that the tool failed there is shown by unity7.service's failed pre-start in the journal.

| Script | Tool that fails | Desktop |
|---|---|---|
| as published | none | 1 of 1 |
| as published | the profile tool, always | 0 of 1 |
| as published | the profile tool, the first time only | 0 of 1 |
| as published | the check, always | 0 of 1 |
| new | none | 5 of 5 (one each: full graphics, low graphics, a half-empty profile, Unity's plugin switched off by hand, a new user) |
| new | the profile tool, always | 12 of 12 (10 of them with low graphics wanted and already in use before the start, so that the tool had nothing to change; one a new user's first login) |
| new | the profile tool, the first time only; ended by a signal | 1 of 1; 1 of 1 |
| new | the check, always | 2 of 2 (once with a half-empty profile) |
| new | the check, always, AND Unity's plugin switched off by hand | 0 of 1 |

The last row is two faults at once: only the check would have put the plugin back. Made once more with +unity33 on 2027-01-01: the person sees the wallpaper only, without panel and launcher; Ctrl+Alt+T and Ctrl+Alt+Del do nothing visible; a text console (Ctrl+Alt+F3) is the way out that was found. With +unity32 the same two faults by reading end each login and lead back to the login screen.

## Rows with the package, 2027-01-01
Each row is a fresh boot. The installed script ran itself; the two tools were covered by stand-ins from before the login screen (rows/package/lay.sh), no installed file was changed.

| Package | Tool that fails | Desktop |
|---|---|---|
| +unity32, published | none | yes |
| +unity32, published | the profile tool, always | no, neither after the automatic login nor after one by password |
| +unity33, gate build | none | yes |
| +unity33 | the profile tool, always | yes |
| +unity33 | the profile tool, ended by a signal | yes |
| +unity33 | the profile tool, the first time only | yes |
| +unity33 | the check, always | yes |

Low graphics wanted while the full profile is stored, so that the tool is needed (+unity33, one boot each): with the working tool the profile was switched and low graphics came. With the tool failing always the desktop came with full graphics, although low graphics were wanted; the shell itself then started the tool once more, in vain.

In each failing row of +unity33 the journal says "failed (...), trying again" and, unless the second try worked, "going on".

Against +unity32 the code differs in unity-lock-guard and in the start script only; the other programs of the package have the same code and data.

## The line in the lock guard
unity-lock-guard covers a session locked by Unity's own lock while the shell is loaded again, and then hands over to the new shell. When that is not done within 5 s it takes over again; now it also asks logind once more whether the session is still locked. This is a precaution for a narrow case known by reading, not seen: Unity's own lock opened by password just during a hand-over. With light-locker, which is installed by default, there is no such hand-over.

Rows with the gate build on 2027-01-01, light-locker off, the new shell held still on purpose, one each: while the session stayed locked the guard stayed, and the login screen came after the 5 s. After a real unlock it ended at once, as before. The new line was shown once, with a state set for the test: the guard ended after the 5 s; the login screen can come up once in that case. Not compared with +unity32.

## Not covered
- Unit tests: the package build runs none.
- A tool that hangs: systemd ends the start after its time limit.
- The wrong call in the tool itself: part 2 of this task.
- The first start of the shell in the row with the switched-off plugin and a working check needs the check to run, as before.

## Publication
Published 2027-01-01 16:16 UTC, snapshot unity-resolute-20270101-u33. Checked afterwards: gate/live-check.txt. Database backup before the repository steps: `~/backups/UNITY-20261223-004-20270101T160738Z`. Snapshot unity-resolute-20270101-u33 on the live unity-resolute-20270101-014; the difference is unity +unity33 with its packages and source. No new binary names. After the update a person has to log out and in again. Part 2, the wrong call in the profile tool itself: UNITY-20270101-001.
