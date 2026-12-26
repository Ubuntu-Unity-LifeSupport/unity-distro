# UNITY-20261226-002: windows without input after the desktop shell crashed

Package: unity 7.7.1+26.04.20260306-0ubuntu3+unity31 (on the published +unity30), published
2026-12-26T11:02:22Z; live check: `gate/target-verification.txt`. Found while reading the crash of
UNITY-20261226-001. Test machine: VirtualBox, the fully published stack, 2026-12-26. Raw output: `raw/`; scripts:
`measure/`; design, review and search: `records/`; the unit test's run: `unit-test/`.

## What the user saw

After the desktop shell (unity in compiz) crashed and was started again by the session:

- a window that had been minimized was gone from the screen and from Alt+Tab; only the second use of its launcher
  shortcut brought it back (one run);
- a window hidden by "show desktop" was drawn and looked normal, but took no clicks and no keys. Show desktop again,
  Alt+Tab, minimize and restore changed nothing; no repair was found short of logging out.

After an ordinary restart of the shell while the desktop was shown, the windows were visible and took clicks by their
input shape, but stayed marked hidden: Alt+Tab did not activate them and a typed command did not arrive.

Reported since 2011 (`records/search.md`, `records/launchpad-pages.md`): LP #851964 ("Can't access minimized window
after Unity restarts", Fix Released in 2013 by the code concerned here; a comment of 2013-03-02 says it still does not
work), LP #986260 (compiz, Confirmed/High, no patch), LP #932189 and #976302 (the same family). No cause is named there.
The file is the same in upstream's `ubuntu/devel` (6f01ccb7) and in Ubuntu's newest series.

## Cause

Unity keeps a minimized window mapped, marks it hidden and empties its input shape, so that the switcher can show a
live preview; "show desktop" does the same to every window. The real input shape is saved in memory and, for a shell
that ends without cleaning up, in the property `_UNITY_SAVED_WINDOW_SHAPE` on the window. Traced (`measure/rem.bt`) and
read:

1. The property could never be read back. `WindowInputRemover::queryProperty()` tested `if (!XGetWindowProperty (...))
   return false;`, and `Success` is 0. The rest of the function had never run and had two more errors (a length computed
   from a count that was not set yet; `(*input[i])` for `(*input)[i]`).
2. For a window hidden by "show desktop" nothing in the new shell looked at the property.
3. For a minimized window UnityWindow's constructor replayed "unminimize, minimize", which saved the empty shape as if it
   were the real one.
4. The hidden mark of "show desktop" was cleared by nobody, not even at an orderly end.

## The change

- `72378db9`: the property is read once and used only when it was read whole and has the length its own header gives; the
  remover's constructor restores the saved shape, or makes the whole window take input when the property cannot be used;
  the shape events that compiz selected on the window stay selected. UnityWindow's constructor runs this recovery for a
  window that carries the property, un-minimizes it if compiz holds it minimized, and clears the hidden mark of a window
  that is mapped, not minimized and not shaded.
- `3784d451`: a failed window tree query, made when the input of a hidden window is removed a second time, is no longer
  ignored, and the list it returns is freed. Read from the code, not seen happening.
- `b6c25e8c`: changelog.

What it costs the user, decided before the code (`records/design.md`): windows that were minimized are on the screen
again after the shell restarts (an ordinary restart did that already); "show desktop" does not survive a restart; the
windows that were brought back do not get the focus until the user picks one. The window that was active when the shell
crashed keeps the focus, as before.

Weighed and not taken: keeping such windows minimized (compiz unmaps them at the start of the new shell, and Alt+Tab
lists only mapped windows); dropping the property and always giving the whole window (a program's own input shape would
be lost); a fix in compiz (it does not know the property).

## Why nothing rightly hidden is touched

By reading (`records/design.md`): a managed window is not mapped when its UnityWindow is constructed in a running shell,
so a window opened while the desktop is shown does not match; a window hidden by compiz itself is unmapped; a
minimized or shaded one is excluded by name; another workspace gives no hidden mark. Measured: see the "stays hidden"
rows. Not covered: a program that sets the hidden mark on its own mapped window (the mark is the window manager's to
set).

## Results

The kill is `kill -KILL` of the test session's own compiz; the session starts the shell again in about a second. "Usable"
means read, about 10 s after: the window is mapped, its input shape is whole, it carries no hidden mark and no saved
property, WM_STATE Normal; these are read from the program's own window. A real click is a row of its own.

| Row | Before (+unity30, published) | After (+unity31, the gated build) |
|---|---|---|
| Desktop shown, shell killed | 0 of 5 usable; nothing repaired it | 5 of 5 usable; a typed command ran once the window was chosen (1), 5 of 5 |
| Window minimized, shell killed | 0 of 5 usable; not in Alt+Tab | 5 of 5 usable; a typed command ran once the window was chosen (1), 5 of 5 |
| Control: a terminal open and focused, shell killed | 5 of 5 unchanged and focused | 5 of 5 unchanged and focused; 52 more runs, focus read each time, a typed command ran 52 of 52 |
| A real click (uinput pointer) after the kill, desktop shown / minimized: on the content, then on the frame's close button | content: not activated / window not on the screen; close button works / nothing there | both: activated, a typed command ran without Alt+Tab, the close button closed it |
| Desktop shown, orderly restart | 0 of 3: marked hidden, not activated by Alt+Tab, typed command did not run | 3 of 3 usable, typed command ran |
| Window minimized, orderly restart | 6 of 6 back | 6 of 6 back |
| Desktop shown, `compiz --replace` | 0 of 1 (marked hidden) | 1 of 1 |
| Window minimized, `compiz --replace` | 1 of 1 | 1 of 1 |
| Shell killed twice in a row, desktop shown / minimized | 0 of 1 / 0 of 1 | 1 of 1 / 1 of 1 |
| One window minimized, then the desktop shown, shell killed | 0 of 1 (both windows) | 2 of 2 back; both windows reached by Alt+Tab in the second run (2) |
| A dialog minimized with its parent, shell killed | 0 of 1 | 1 of 1, both windows |
| Maximized / fullscreen window, desktop shown, shell killed | 0 of 1 / 0 of 1 | 1 of 1 / 1 of 1, still maximized / fullscreen |
| xeyes (a shaped window), desktop shown, shell killed | 0 of 1 | 1 of 1, its 98 bounding rectangles kept |
| A terminal on another workspace while the desktop is shown here, shell killed | that terminal fine; the one here 0 of 1 | both fine |

(1) After show desktop pressed twice and Alt+Tab, the script's "repair" steps; in the traced runs below after Alt+Tab alone.
(2) In the first run both windows were terminals, and Alt+Tab switches programs, not windows: the first terminal was
never the active one, and the "typed command ran: True" printed for it in `raw/c3-a3.txt` is the second terminal's.

The click rows (`raw/click-*.txt`, `measure/clickrow.py`, one run per case and version) also read the input shape of the
frame compiz puts around the window: after the kill on +unity31 it is the same as when the window was opened. The
control clicks behave the same on both versions. xeyes is not activated by a click with or without a crash (it asks for no
input focus), so for it only the shapes are compared: equal to the opened state.

With the option `show_minimized_windows` off nothing changed: compiz unmaps such windows itself, no property is
involved, and after two kills they are still minimized on both versions, 1 run each for show desktop and minimize
(`raw/opt-*.txt`); they are not in Alt+Tab then, on both versions. This is outside the change.

Stays hidden (the same states before and after the kill, and the same on both versions; 1 run before, 3 after): a
shaded window, a window started iconic, a window on another workspace. Desktop shown, then a new window opened: the new
one works, the old one stays hidden; pressed again, both are hidden.

A recovered window used again, traced (`raw/ra1-*`, one run each after "desktop shown" and "minimized"; two more each with
a prototype of the same code): minimized by the key and brought back by Alt+Tab; minimized by its launcher
shortcut (Super and the icon's number) and brought back by it (option `launcher-minimize-window` on for the row); show desktop twice. Every step as on a window that
was never recovered, each minimize through Unity's own handler; the switcher shows the live preview of the recovered
window after it was minimized again (`pictures/switcher-preview.png`).

Unchanged: minimize and bring back 20 of 20, orderly restart while minimized 6 of 6, show desktop with two windows 5 of 5;
a lock and unlock; a return from a text console after 20 s; a key pressed quickly after Super (measured 52 to 370 ms) received and acted on 32 of 32 (the fix of +unity29); the smoke script's output equal before and after.

### The focus

The window that was active when the shell ended keeps the focus, after an orderly restart (3 of 3) and after a crash.
If the desktop was active, an open window can be active afterwards (the control click rows, on both versions). A
window that was brought back after one crash does not have it (0 of 10; the desktop does): a command typed at once does
not reach it, after Alt+Tab or a click it does. The changelog says "do not get the focus until the user picks one";
exceptions seen: an un-minimized window had the focus after an orderly restart (6 of 6, as before the change), after
`compiz --replace` (as before) and after two crashes in a row.

### The unit test

`tests/test-input-remover/test-input-remover-recovery.cpp`, 13 checks. **The package build runs no unit tests**
(`debian/rules` sets `-DENABLE_UNIT_TESTS=OFF`). It was built and run in a separate clean chroot with them enabled
(`unit-test/`; that build stops on purpose before packaging): under the project's dummy X server 0 failed, under Xvfb 0
failed in 3 of 3, with address and leak sanitizer clean. The original source fails 5 checks. Mutants: the reader's
test inverted again fails the check with two saved rectangles (the others get the whole window from the new fallback,
which is right for them); the length not checked reads past the buffer (sanitizer); the selection mask not read, and no
whole-window fallback, fail their checks.

### Seen by the way

- A shaded window moves 10 pixels to the left at a restart of the shell, on the published version too.
- One control run was first counted as "the typed command did not run": the terminal had taken it with one character
  doubled (`raw/kill-a2-history.txt`). Likely, not shown: the test keyboard held a key longer than the 500 ms after which
  key repeat starts.
- With the desktop active, the terminal was reached by the first Alt+Tab in some rows and by the second in others.

## Run and owed

Run: every row above. Of the design's list (`records/design.md`, "Tests" and the added rows):
- not run: whether the shape of xeyes is still followed after the recovery when the program changes it; the switcher's
  picture before any crash (only after one); the spread; the memory row (dropped at the design review).
- moot: "still minimized, first launcher click brings it back" - the design was changed to un-minimize.

Not run beyond that list: a real mouse or keyboard (both were virtual devices on the test machine); real hardware; a second
monitor; a program with an input shape of its own in a live session (none was found among the installed programs; the unit
test's two rectangles cover the code); a program that sets the hidden mark on itself; a shaded window that carries the
property; the second commit's path (read only); a stock Ubuntu system (the file is the same text there). Rows with one run
are marked by their counts. `raw/c3-live-1.txt` and `c3-live-2.txt` hold two void dialog runs (the dialog had not been
minimized); the counted one is in `c3-live-3.txt`.

The traces of the published version (`raw/live30-tr-*`) were taken again at 10:55 UTC: the first ones of 07:24 UTC, which
`records/trace-summary.md` describes, were overwritten by the prototype's (`raw/proto-tr-*`). The new ones show the same:
no successful read of the property.
