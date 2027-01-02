# Adversarial Verifier, unity +unity37 (UNITY-20261225-009 and UNITY-20270102-001)

It read files and packages and operated no machine.

## Round 1

**INCOMPLETE.** I found no fault in the code or the packages, and no new build is needed. One row on a dangerous path is void, and two pictures do not fit the record.

## Findings, by weight

**1. The row "Nemo not executable" is void: the menu entry was most likely never chosen.**
- Places: README.md:38, gate/target-test.txt:21, raw/nemo-not-executable.txt.
- While `CallWhenReady` waits without an owner of `org.Nemo`, it asks the bus every 100 ms for 15 s. Each answer is an error.
- `noexec.sh` listens for `type='error'` and prints up to 8 kinds of line. Only 6 were printed, so nothing was cut off. There is no error, no Activate and no start request from Unity among them.
- The one StartServiceByName pair is at 07:00:50, after the 20 s wait. By reading, it is the script's own `gio list`.
- The warning "was not ready ... in time, not called" is missing too, although the script looks for it and 20 s is longer than the limit. The row with the stopped Nemo does show that warning.
- So "no request, files there" shows nothing here.
- **Do:** run the row again and require both the warning and a picture of the menu. Otherwise move it to "Not tested" in both files.

**2. Pictures 1 and 2 show Ubuntu's crash dialog, and the card does not mention it.**
- Both (08:56 local, 06:56Z) show "Обнаружена ошибка в системной программе. Вы хотите сообщить о проблеме сейчас?".
- README.md:40 says crash files "none", target-test.txt:23 says "no new crash file", and the raw file says 0 at 06:59Z.
- The report may be old, but that has to be shown. `W()` in `rows37.sh` drops windows without a title, so the raw rows could not show this dialog.
- **Do:** name the program, the time of the crash and who removed the file. Until then the PASS in target-test.txt:23 is not supported.

**3. Picture 4 is not from the row it is cited for.**
- It shows 09:01 (07:01Z). The two runs of "chosen twice" were at 06:53 and 06:59Z and had ended by 06:59:55Z.
- At 07:01Z the "put back, chosen again" part of `noexec.sh` was running, so it probably shows that single question.
- It shows one question. "Exactly on top of the first" (README.md:28) cannot be seen in it. The raw file shows two requests and the files kept, no more.
- **Do:** remove "(picture 4)" or take a new one. Mark "exactly on top" as seen by the tester, if it was.

**4. A drive that fails to mount still goes dead. This is old behaviour, but the papers say otherwise.**
- `VolumeImp::Mount()` emits `mounted` only on success, and `Open()` runs only after that. After a failed mount or a cancelled password, neither the 30 s timer nor the window signal exists.
- "Starting" then stays 31.5 s with Pulse. With None or Blink it stays until another trash or drive opening ends it (by reading).
- **DESIGN.md:28** is wrong for this case: "NO WINDOW COMES: the waiting ends after 30 s, with every launch animation." Add: "not if the drive could not be mounted; then it is as before".
- **README.md "To know":** add the same sentence.

**5. The test `AnswerAndLimitTogether` probably does not test the deadline check.**
- Place: test_call_when_ready.cpp:249, for CallWhenReady.cpp:198.
- The limit timer is attached first and has the same priority as the answer, so it runs first and cancels. A small GLib script of mine gave the order limit, then answer.
- The test should therefore pass without line 198, and no test covers a suspend. The line itself is right.
- **Do:** say so in the card, or take the line out once by hand and run the test.

**6. Smaller points in the papers**
- **DESIGN.md:40**, "The object's end (reload, exit of the shell) cancels": the file manager is a static object, and the plugin has 19 UNIQUE symbols, so glibc keeps it loaded (by reading). A plugin reload probably does not cancel; the one request can still go out within its 15 s. Change to "exit of the shell".
- **README.md:17:** replace the old test result with `xt7.txt`. On the final commit: 9 (three runs), 153, 17, 55, 11, 82 and 90 pass.
- **README.md:18:** "the two new ones" should read "the two tests StartingEndsWithUnknownWindows". Only the part in StorageLauncherIcon.cpp was taken out.
- **PAPER.md and DESIGN.md** name run1, loc.txt, drive.txt, ask.txt, more.txt and cold.txt. None is in the card under that name.
- **DESIGN.md:8 and :71:** "153 ms" and "warm 0.32 s" are in no raw file.
- **PATCHES.md:** the third row, for `d63a46c1`, is only on B's branch and must come in with this release.

## The questions
1. **Empty Trash:** I could not refute it.
   - **Twice or late:** there is one send per press. A repeated press during the wait is ignored, and the limit counts suspend time.
   - **Another instance:** the call goes to the unique name that answered, without auto-start.
   - **Lifetime:** the callbacks, the timers that end themselves, the cancellable and the GVariants are correct.
   - **What is left:** Nemo may hang between its answer and the call. DESIGN says so.
2. **"Starting":** Nautilus and APPLICATION icons are unchanged. The mark ends on all monitors, and the window connection ends with its object. Windows of other programs cost one comparison, or one id lookup during a wait. A window without an application ends the wait early, by design.
3. **Tooltip:** no correct tooltip is lost. At -1 the place was always read outside the vector. Keyboard navigation never calls `ShowTooltip`.
4. **Tests in the build:** the 9 `CallWhenReady` tests ran and passed. The icon tests, including the tooltip's, do not run there.
5. **Packages:**
   - File lists, modes, maintainer scripts and schemas equal +unity36, apart from the build-id paths in the debug packages. Dependencies differ only in the version.
   - 28 PNG files have other bytes but the same pixels.
   - All manifest hashes match, the tarball equals `8c9c5af9`, and the tree hash is right.
6. **Changelog:** 14 lines added, none removed. Both wordings may stand with the card's explanation, plus the sentence from finding 4. They are not worth a new build.
7. **Numbers:** apart from the above, the README, target-test.txt and PATCHES agree with the raw files. B's card agrees with its rows and pictures.
8. **Private words:** no quoted letters or security hints. The scripts contain the test machine's user name and password, which your notes call not secret. The public changelog has the usual maintainer address.

## What a person can lose
- **Files:** I found no way beyond what they ask for. With Nemo's own question switched off, "Empty Trash" now really empties at once, where before it often did nothing.
- **Comfort:** a second question after choosing twice, an extra window, and a dead drive icon after a failed mount.

## Not checked
- Anything on a machine: I did not run the shell, the tests or Nemo. I did not take out line 198.
- Nautilus as the default, several monitors, a real USB stick and a real suspend: by reading only.
- Where the crash dialog came from: the activity log has nothing on it.

## Round 2

**PASS** for the package: source `8c9c5af9` and the .debs are unchanged, and I have nothing open against the code. Four corrections to the papers are left. Make 1 and 2 before the gate; none needs a build.

**Point 1, your reading is right, and my first conclusion was wrong.** I wrote that the entry was most likely never chosen. I tested GLib here with a desktop file of my own: with the program not executable, `DesktopAppInfo.new` gives NULL, and executable again it is found. So `Activate()` returns false, `CallWhenReady` never starts, and only `locations_changed` is emitted. That explains why there was neither an error nor a warning.

**Left to correct**
1. **README.md:38, "(pictures 6 and 7, before and after the choice; ...)".** Picture 7 (09:16) shows an **empty** trash, while the row says "files there".
   - The raw file has 3 files 18 s after the choice. Then `twice.sh end` at 07:16:06Z empties the trash itself, so picture 7 was most likely taken after that.
   - Write: "picture 6 before the choice; 18 s after it 3 files, raw file; picture 7 was taken after the script had emptied the trash at its end". Or take picture 7 out.
2. **raw/rows-with-the-package.txt:88, "crash files: 0".** The new list has ten crash files, all older than that line. `rows37.sh` does not print this line.
   - Say in README.md:46 what it counted (new ones only?), or that it is wrong.
   - README.md:40 and target-test.txt:23 are right by the new list.
3. **README.md:38, "so there is no request".** The raw file only says "7 of 523" lines about Nemo or the trash, without saying which. The old `nemo-not-executable.txt`, with "EmptyTrash calls: 0", was removed. Put it back and name it in the row.
4. **target-test.txt:21** may stand. For the reader, add "(unity finds no program to start)".

**For the coordinator, not against this release:** the list has a crash of our own `unity-panel-service` at 07:06:36 local (05:06Z), after +unity36 was published (04:23Z) and before +unity37 was installed. The card does not say whether a tester caused it. Someone should look at it. `cinnamon-session-binary` at 00:36:58 is also from today.

**The other points are settled**
- **Crash dialog:** explained. The newest crash file (07:37 local) is older than the installation (08:41).
- **Question twice:** two windows of Nemo at the same place and size. Two answers of "no" were needed, and 3 files stayed. Picture 4 is the first question, as the card says.
- **Failed mount:** README.md:47 and DESIGN.md:28 are right.
- **Clock check:** without line 198 all 9 tests pass, three times. README.md:18 says so honestly.
- **Smaller points:** the test numbers equal `xt7.txt`, the file names are explained, and the reload sentence is corrected.
- **PATCHES:** the row for `d63a46c1` is not in yet. Check after the merge that it is there.

**Not checked:** anything on a machine, Nautilus as the default, several monitors, and a real suspend.

The four corrections of round 2 are made; picture 7 is taken out.
