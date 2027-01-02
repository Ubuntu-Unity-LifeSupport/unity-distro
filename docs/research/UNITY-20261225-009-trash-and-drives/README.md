# UNITY-20261225-009: the trash does not open a second time, and "Empty Trash" does nothing

## What a person sees (unity up to +unity36, file manager Nemo)
- The trash is opened from the Launcher, by a click or by Super+T, and closed. The next press does nothing, for about half a minute; the same with the icon of a drive. Super+T every few seconds opened it 2 of 10 times.
- With the launch animations "None" and "Blink" the icon stayed dead after the first opening in every try, up to 90 s; by reading until the shell starts again.
- "Empty Trash…" in the icon's menu does nothing when no window of Nemo is open, which is the ordinary case.

## Cause
Unity asks the file manager which window shows which place. Nautilus tells; Nemo does not (`raw/nemo-tells-no-windows.txt`). So the icon waits for a window it never sees, marked as "starting", and ignores presses meanwhile. Only the launch animation "Pulse" ends that mark, after 31.5 s.
"Empty Trash" starts Nemo and calls it at once, before Nemo has the interface; the call comes back as an error and nobody asks again. `PAPER.md` has the measurements, `DESIGN.md` the design with the review by a Design Challenger.

## Change, unity +unity37
- `579dc342`: where the file manager does not tell its windows, the mark "starting" ends when a window of the default file manager opens, or after 30 s.
- `230c71c9`: "Empty Trash" waits until Nemo has the interface, 15 s at the most, and asks once. Emptying cannot be undone: the request goes only to the instance that has answered, and nothing is sent after the limit. Nemo asks its question as ever.

## Tests
`tests/test_call_when_ready.cpp`, 9 tests with a service on a private bus, in the package build; new tests for the icons of the trash and of drives need a display and are run by hand (`raw/tests-with-display.txt`, on the final commit: 153, 17, 55, 11, 82 and 90 pass).
Without the part in `StorageLauncherIcon.cpp` the two tests `StartingEndsWithUnknownWindows` fail (`raw/tests-without-the-repair.txt`). `AnswerAndLimitTogether` passes without the check of the clock before the call too (`raw/test-without-the-clock-check.txt`): in it the limit comes first and ends the waiting. So that check, and a suspend, are covered by reading only.

## Rows on target with the package, 2 January 2027
Source `8c9c5af9`, sbuild, published stack but for unity; the running plugin equals the .deb. `tests/rows37.sh`, `raw/rows-with-the-package.txt`; before: +unity36 with the same script (`raw/super-t-before.txt`), or earlier measurements on +unity35.

| Row | Before | With +unity37 |
|---|---|---|
| **Emptying with Nemo's question switched off**, 5 times: 3 files in the trash, two more put in 1 s after the request | | one request each; the 3 are gone, the two are still there 20 s later, 5 of 5 |
| "Empty Trash…", Nemo not running, 5 files: answer no / yes | nothing happens | question, one request each; no: all 5 there, 5 of 5; yes: gone, 5 of 5 (pictures 1, 2) |
| The first "Empty Trash…" after a cold start of the machine, 8 s after the Launcher is there | | question, one request (`raw/after-a-cold-start.txt`, picture 5) |
| The entry chosen a second time while the question is open | | a second request and a second question, exactly on top of the first: after "no" one has to answer once more. Nothing is lost (places of both windows in `raw/chosen-twice-and-without-nemo.txt`; picture 4 has the first) |
| Super+T ten times, closed at once, 3 s pause | 2 of 10 | 10 of 10 |
| Super+T six times, open for 5 s | 2 of 6 | 6 of 6 |
| Trash by mouse / drive by mouse, ten times | 2 of 4 drive (`raw/drive-before.txt`) | 10 of 10 / 10 of 10 |
| Double click on the trash / on the drive | | one window, 5 of 5 / 3 of 3 |
| Double click while another window of Nemo is closed | | one window, 5 of 5 |
| Another window of Nemo opens while the trash starts; an older one is open | | the trash opens, both |
| Launch animation None / Blink, three presses | once / never | 3 of 3 / 3 of 3 |
| Drive not mounted, pressed twice within about 2 s | | mounted, one window (picture 3) |
| Nemo stopped by the tester for 20 s, "Empty Trash…" meanwhile | | no request, files there, a warning in the journal |
| Nemo cannot be started (not executable) | | nothing happens, files there: unity finds no program to start and gives up at once, so there is no request (0 calls, `raw/nemo-not-executable.txt`) and no warning. Picture 6 is the menu just before the choice; 18 s after it the 3 files are there (`raw/chosen-twice-and-without-nemo.txt`) |
| Back to +unity36 and forward | | nothing removed, `dpkg -V` silent (`raw/back-and-forward.txt`) |
| Programs of the session, failed units, crash files | | the same (a helper of update-notifier ran at that moment); none; no new one (`raw/smoke-before.txt`, `smoke-after.txt`) |

## To know
- A press while the trash's window is open opens one more window, as before after the half minute. Nemo would have to tell its windows; that is on the list.
- Trash and drive pressed within the same second: when the window of the one comes, the waiting of both ends, so a second click on the other can go through and open a second window. By reading.
- "At every press" in the changelog means every press after the window has come: while it is still opening a second one is ignored, so that a double click opens one window.
- The window "Обнаружена ошибка в системной программе" in pictures 1, 2, 4 and 6 is Ubuntu's offer after a login to report older crashes. The list of the crash files with their times is at the end of `raw/chosen-twice-and-without-nemo.txt`; the newest is of 07:37 local time, before +unity37 was installed (08:41). "crash files: 0" in `raw/rows-with-the-package.txt` counted only files from 08:00 local time on. The one of unity-panel-service of 07:06 is UNITY-20270102-002, with a cause of its own.
- A drive that could not be mounted, for instance after a cancelled password: its icon stays "starting" as before, 31.5 s with "Pulse", with "None" and "Blink" until another opening of trash or drive ends it. By reading.
- With Nemo's question switched off, "Empty Trash" now empties at once, where it often did nothing before.
- "Until the next login" in the changelog is by reading; 90 s were measured.

Not tested: Nautilus or another file manager as the default; a real USB stick; real hardware; several monitors.
