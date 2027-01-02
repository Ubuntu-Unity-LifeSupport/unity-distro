# UNITY-20261225-009: storage icons and "Empty Trash" with Nemo (design, revision 2, A, 2 January 2027; Design Challenger on revision 1: APPROVE WITH CHANGES, all eight taken)

For the unity after +unity36. Measurements and cause: PAPER.md. Read on f7b19de0; nothing is coded. Touches neither lock nor login.

## More measured since the paper
- Drives (drive.txt): a small disk image, mounted, its icon in the launcher. Click: opened; 5 s after closing: nothing; after 45 s: opened; after 5 s: nothing. So the drives are the same.
- The icon of the file manager itself is not concerned, by reading: it is an application icon and gets "running" from the windows of its application.
- "Empty Trash" by hand on the bus, Nemo not running (ask.sh, ask.txt): the interface is there 153 and 163 ms after the first question. Then ONE request. Nemo shows its own question "Очистить корзину? Все объекты в корзине будут безвозвратно
  удалены" in front, in its language. "Отменить": 3 of 3 files still there. "Очистить": 6 files gone. Nemo ends by itself afterwards. 1 run each.
- After the Challenger (more.txt): bamf gives nemo.desktop for Nemo's windows and nothing for nemo-desktop's. Properties.GetAll("org.Nemo.FileOperations") gives an error while the interface is missing and an empty list when it is there. The real
  order, Activate, wait, one EmptyTrash, with the question switched off in Nemo: 4 files gone, a file put in 2 s later stays, no window opened.
- WORSE THAN THE PAPER SAYS: the mark "starting" is ended after 31.5 s only by the launch animation "Pulse", the default. With "None" and "Blink" (settings of Unity's plugin) nothing ends it: after one opening the trash was dead 45 and 90 s
  later (None: opened, nothing, nothing; Blink: nothing three times, the mark was still there from the row before), by reading until the shell starts again.
- Dropping a file on an icon does not exist at all today (Launcher::ProcessDnd* are empty, UNITY-20261223-011). CopyFiles() is called from nowhere a person can reach. So B is the trash only; CopyFiles() is left alone.

## A. An icon does not wait for a window it can never see
TODAY: ActivateLauncherIcon() sets STARTING, opens, and ignores everything while STARTING is set; it ends when RUNNING comes, or after 31.5 s of blinking. With Nemo RUNNING never comes.
NEW
1. NemoFileManager::Open() notes "a window is expected" and starts one timer of 30 s. It listens to ApplicationManager::window_opened (connected once, in the constructor, through sigc::mem_fun on the trackable manager). Nothing expected: the
   handler returns at once, so no window of other programs costs a call to bamf. Expected: a window whose application is the default file manager (its desktop id is compared with the default for inode/directory), or has no application yet,
   ends the waiting. The timer ends it too.
2. The end of the waiting emits locations_changed. Only the storage icons listen.
3. FileManager gets `virtual bool KnowsWindows() const` (true; Nemo part: false). StorageLauncherIcon::UpdateStorageWindows(), which runs at locations_changed, then ends STARTING on all monitors and skips the rest of its animation, if the
   file manager does not know its windows and the icon is not of type APPLICATION.
WHICH ICONS: the trash and the drives. Not the file manager's own: Nemo's is a plain application icon; the type check keeps Nautilus' own icon as it is when Nemo is the default.
WHAT IT SHOWS: it blinks from the press until Nemo's window is there, about a second, then it is as before the press. Before: up to half a minute of blinking. It still shows no mark for "running".
NAUTILUS as the default: KnowsWindows() is true, nothing changes. CAJA, THUNAR and others: they get the Nemo part today and block in the same way; by the comparison with the default they are cured too.
NO WINDOW COMES: the waiting ends after 30 s, with every launch animation. Not if the drive could not be mounted; then it is as before (Verifier, 2 January).
A SLOW MOUNT: Open() runs only after the mounting, so a second click meanwhile is ignored as today.
A DOUBLE CLICK: the second click falls into the first second, before the window is there, and is ignored as today. A click after the window is there opens one more window, as today after the half minute. That is a loss against an ideal, not
against today; the cure is C.

## B. "Empty Trash…" waits for Nemo, asks once
NEW: a small class for it, with bus name, path, interface and time limit as parameters; it uses GDBus directly and not unity's DBusProxy, which queues a call for up to 30 s and then sends it, and whose callbacks do not come after a cancel.
1. The press starts ONE timer of 5 s and one GCancellable. Nemo is activated as today. Nemo not installed: end at once.
2. Who owns org.Nemo? Everything after that goes to this owner's unique name (":1.x") with NO_AUTO_START, so the bus never starts a Nemo for it.
3. Properties.GetAll for the interface at this owner; one question at a time, the next 100 ms after the answer. The owner is gone or another one: back to 2, inside the same 5 s.
4. The interface is there, and the 5 s are not over by the clock at this moment: ONE EmptyTrash to the same unique name, NO_AUTO_START. Whatever comes back, nothing is sent again.
5. The timer: cancels what is under way, ends the waiting, one warning in the journal. Nothing is sent later.
6. While it waits, another press does nothing. The object's end (exit of the shell; probably not a reload, the object is static) cancels; no callback touches it afterwards.
Left: Nemo hangs in the milliseconds between its answer and the request; then the request lies in Nemo's own queue.
WHO ASKS: Nemo, always the same question as from its own menu. A person who switched the question off in Nemo (org.nemo.preferences confirm-trash false; default true) gets none, here as there.
Nautilus: untouched.

## C. On the list for May, not now
A patch in Nemo that tells its windows. What a person gains: the trash's and a drive's icon show that their window is open, a click brings it to the front instead of opening another, and the spread shows them.
Between A and C lies a guess in unity: remember the next Nemo window after an opening as the trash's until its title changes. Not proposed: wrong as soon as a person goes to another folder with the same title, or opens tabs.

## Tests
A, with the mock file manager: (1) KnowsWindows false, activated by key (all monitors) and by mouse (monitor 0), locations_changed: STARTING gone, the next activation opens again; (2) KnowsWindows true, no windows: STARTING stays;
(3) an icon of type APPLICATION keeps it; (4) the drive's icon as (1).
B, the class on a private test bus under an invented name, NEVER org.Nemo (a test run by hand in a session must not ask a real Nemo): interface late by 300 ms: one request; never there: none; a question that is never answered: none after the
limit, and the next press works; an answer after the limit: none; the owner changes between answer and request: none to the new one without a new question; the request answers with an error: no second; two presses: one; destroyed while waiting: none.

## Rows on target, before (have) and after
| # | Row |
|---|---|
| R1 | trash: 10 x Super+T, closed, 3 s pause; window open 0 and 5 s. Before: 3 of 10, 2 of 6 |
| R2 | the same by mouse, and the drive's icon by mouse |
| R3 | double click on the trash: one window, 5 times |
| R4 | another Nemo window is opened by a person while the trash is starting; a press of the trash while an older Nemo window is open |
| R5 | "Empty Trash" without Nemo running, 5 files: question there; no: all 5 there; yes: gone. 5 times each; the requests counted on the bus: one each. With a window of Nemo open: once each |
| R6 | a second choice of the entry while the question is open: what Nemo does, nothing lost by it |
| R7 | THE DANGEROUS ONE: the question switched off in Nemo: one request on the bus, files put in 1 s afterwards stay; 5 times |
| R8 | Nemo frozen (SIGSTOP) with its window open: press, the warning after 5 s, Nemo continues: no request, no question. Nemo not executable: the warning; repaired, pressed again: works |
| R9 | launch animations None and Blink: the trash opens a second and a third time |
| R10 | a drive that is not mounted: click, second click during the mounting; the first "Empty Trash" after a cold start: how long until the interface is there |
| R11 | programs of the session, smoke.sh, no crash in the journal (searched as in UNITY-20261229-008). Nautilus as the default only if it installs without trouble, else NOT TESTED |

## After the approval (2 January)
- Cold starts of target (cold.txt), Nemo activated at the first sight of compiz, disk 95 to 97 % busy: the interface after 1.55, 3.95 and 1.79 s; warm 0.32 s. By C's rule the limit is 15 s instead of 5, and the trash's icon blinks while "Empty Trash" waits.
- The limit counts the time of a suspend (CLOCK_BOOTTIME).
- C on R3: does anything else end "starting"? By reading no: with Nemo UpdateStorageWindows() runs at the icon's creation, at the end of the waiting for a window and at the end of the waiting of "Empty Trash". Row R3 with another window closed or activated at the same moment.
  A small mixture is left: the end of one waiting ends the blinking of all these icons.

Files named here are in `raw/` under other names: run1 is not kept (void), run2 = presses-before, loc = nemo-tells-no-windows, drive = drive-before, ask = asked-by-hand, more = animations-and-order-before, cold = nemo-after-a-cold-start. Single numbers that are in none of them were seen and not kept.
