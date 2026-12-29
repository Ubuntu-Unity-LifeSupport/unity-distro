# UNITY-20261223-014: shortcuts and layout switching with a Russian layout, measured

**Correction, 2026-12-29 (UNITY-20261225-006): row 20 was wrong. "Allow different sources for each window" works; our first
test had switched a key that Unity does not read.**

Measured on 2026-12-25. Measuring only; no code, no design. Test machine: target (VirtualBox), the fully published stack
(stackcmp 59 of 59). Unity was +unity25 for the first rows and +unity27 for the repeated ones; the column says which.
Raw output: `raw/`; scripts: `tests/`; pictures that carry a row: `pictures/`. The machine was put back as it was afterwards.

## How

- **Layouts set the settings panel's way.** The panel "Text Entry" (unity-control-center) writes
  `org.gnome.desktop.input-sources sources` (and `current`) and the switch keys into
  `org.gnome.desktop.wm.keybindings switch-input-source` / `-backward`. I set `sources` to us, ru with gsettings.
  The switch keys were captured in the real panel once, with keys, and a settings watcher running
  (`raw/panel-writes.txt`): Ctrl then Shift writes `<Primary>Shift_L`, Shift then Ctrl `<Shift>Control_L`,
  Alt then Shift `<Alt>Shift_L`, Shift then Alt `<Shift>Alt_L`, Caps Lock `Caps_Lock`. For the rows these values were
  then set with gsettings.
- **Keys.** Every key in the rows was pressed by key position on a second keyboard made with uinput inside the guest
  (kernel input events, as from hardware; `keyd.py`). No xdotool, no synthetic X events. The vbox server's keys were
  not used: the uinput keyboard goes the same way through the X server and lets a script read the result at once.
  Not covered by this: anything specific to a real USB or laptop keyboard.
- **What was read.** The active layout from the X server (first layout of the list; Unity reorders the list instead of
  changing the group); the clipboard; the list of windows; screenshots taken inside the guest; the journal.
- The interface language of the test user is Russian (menus and mnemonics are Cyrillic).

## Table

"us" = the same row with the English layout active, as the control.

| # | Row | With ru | With us | Unity | Note |
|---|---|---|---|---|---|
| 1 | Ctrl+A, C, X, V, Z in a GTK3 editor (pluma) | works | works | +25 | `raw/app-pluma-ru.txt` |
| 2 | Ctrl+S in pluma | works | - | +25 | save dialog opens |
| 3 | Ctrl+A, C, X, V, Z in a GTK4 text field (zenity) | works | - | +25 | `raw/app-others-ru.txt` |
| 4 | the same in a Qt 6 text field (kdialog) | works | - | +25 | |
| 5 | LibreOffice Writer: Ctrl+A, C, X, V, Z, S | works | - | +25 | the script's own "DOES NOT" lines there are a fault of its first read; the clipboard values show the keys worked |
| 6 | Terminal: Ctrl+C (interrupt), Ctrl+Shift+V, Ctrl+Shift+N, Ctrl+Shift+T, Ctrl+D | works | works | +25 | Ctrl+Shift+C not tested (needs a selection made with the mouse) |
| 7 | Super tap (Dash), Alt tap (HUD), Alt+F2 | works | works | +25, +27 | one Super tap of twelve did nothing right after a layout switch, with us |
| 8 | **Super+A, Super+F, Super+M (Dash lenses)** | **does not: 0 of 12 on +25, 0 of 9 on +27; the letter is typed into the desktop's search box** | works 12 of 12 on +25, 8 of 9 on +27 | +25, +27 | `raw/matrix-m2-dash.txt`, `matrix-m3-unity27-dash.txt`, one pair of pictures `pictures/matrix-m2-lenses.png` (us above, ru below); by the same code Super+V and Super+C (not run) |
| 9 | Super+1, Super+4 (launcher icons), Super held (number overlay) | works 4 of 4 | works | +25 | |
| 10 | Super+T (trash), Super+W (spread), Ctrl+Super+D (show desktop), Alt+F1 and the quicklist | works | works | +25; Super+W and Ctrl+Super+D also +27 | `pictures/win-w1-a.png`, `pictures/win-w2b-a.png` |
| 11 | Ctrl+Alt+T, Ctrl+Alt+L, Super+L | works | works | +25, +27 | lock: LockedHint yes, unlock by typing the password |
| 12 | Global menu by Alt+letter (Russian menus: Alt+Ф, Alt+П) | works | does not (expected: the mnemonics are Cyrillic letters) | +25 | F10 opens the menu with both (`pictures/win-w1-menu.png`) |
| 12a | Global menu by Alt+letter with an English interface (the editor started in English: Alt+F for File) | works | works | +27 | `pictures/win-w2b-menu.png`; Alt+letter without a mnemonic did not open the HUD in this run (it did in row 13's) |
| 13 | Alt+letter that is no mnemonic | opens the HUD | opens the HUD | +25 | not layout specific; candidate only if unwanted |
| 14 | Super+letter that is no shortcut (Super+D) | the letter is typed into the application | the same | +25 | not layout specific |

Switching (`raw/switch-4.txt`, `switch-5.txt`, on +25):

| # | Switch key | Switches | When | Side effects |
|---|---|---|---|---|
| 15 | Super+Space (default) | yes, 6 of 6 | on press of Space | - |
| 16 | Ctrl+Shift, either order, either stored form | yes, 6 of 6 | on release of the second key | Ctrl+Shift+N and Ctrl+Shift+V in the terminal still work and do not switch the layout (the known trap is not there) |
| 17 | Alt+Shift, either order | yes, 6 of 6 | on release | the HUD does not open (`pictures/switch-after-six.png`) |
| 18 | Caps Lock | yes, 6 of 6 | on release | Caps Lock no longer turns capitals on (state stays off) |
| 19 | **Keyboard indicator in the panel** | **shows the same globe icon for us and for ru; no letters** | | `pictures/indicator-us-ru.png` |
| 20 | "Allow different sources for each window" | **works** (corrected on 2026-12-29): each window keeps its layout, 5 of 5 changes between two programs, again 5 of 5 after a new login, 3 of 3 between two windows of one program | | `raw/per-window-corrected.txt`. The first test (`raw/per-window.txt`, "no effect") had set `org.gnome.desktop.input-sources per-window`; the panel sets `org.gnome.libgnomekbd.desktop group-per-window` |

Login screen and lock screen (`raw/greeter-*.txt`, `lock-*.txt`, on +25 and +27). Both are LightDM's GTK greeter:
light-locker locks by switching to a LightDM greeter on VT8, so the unlock screen and the login screen are the same
program. Unity's own lock screen is not used.

| # | Row | Result |
|---|---|---|
| 21 | Where the greeter's layouts come from | from the X server's system configuration (`/etc/X11/xorg.conf.d/00-keyboard.conf`, written by `localectl`/the installer), not from the user's input sources. The accounts service has the user's `InputSources` (us, ru); the greeter does not use them |
| 22 | This machine (installed with a British keyboard): greeter and lock screen | layout gb only; no key changes anything; the user's ru is not available. A password of digits or Latin letters can be typed; a Cyrillic one cannot |
| 23 | **System keyboard set to us,ru with Alt+Shift, as an installation in Russian would (both system files changed for the test, then restored)** | greeter and lock screen start with us whatever the session had; **Super+Space and Alt+Shift switch**; Ctrl+Shift and Caps Lock (if the user chose them in the session) do not |
| 24 | **Which layout is active on the greeter** | **not shown anywhere**: the greeter's panel has no layout indicator (`pictures/greeter-g1-gb-g5-usru.png`); a user who switched by accident types the password in the wrong layout without a sign |
| 25 | `grp:win_space_toggle` on the greeter | set by our unity-session script (+unity9); with one system layout it has nothing to switch |
| 26 | Password typed at the greeter with ru as the user's first source | works (the greeter does not take the user's sources, row 21); the session then starts with ru active |
| 27 | Seen by the way | after a login with the changed system keyboard the session's `xkb-options` got `grp:alt_shift_toggle` written into the user's settings (reset afterwards); the greeter shows the language as "C.utf8" |

## Tasks that came out of the failing rows

- UNITY-20261225-003: row 19, the keyboard indicator shows the same icon for every layout.
- UNITY-20261225-004: row 8, the Dash's lens shortcuts with a non-Latin layout.
- UNITY-20261225-005: rows 21 to 24, the greeter's layouts, switch key and missing indicator.
- UNITY-20261225-006: row 20. The option works, the first test used a wrong key. What is left of the task, by reading only: after
  a restart of window-stack-bridge the option stops until it is switched off and on.
- Not tasks, not layout specific: rows 13 and 14.

## Not measured

- Stock Ubuntu's GNOME for comparison: no machine with it here; the column "differs from stock" is therefore empty.
- A real keyboard; an installation actually made in Russian (row 23 imitates its two system files).
- Ctrl+Shift+C in the terminal; Super+V and Super+C; the HUD's own search with Cyrillic text; input methods (ibus engines).

## A series run twice

The window and menu rows were repeated on +unity27 twice: the pictures of the first repeat were lost before they were
looked at (a failed copy from the test machine), so the rows were run again (`raw/win-w2b-unity27.txt`). That second run
started the editor in English, so it gives row 12a instead of a repeat of row 12. `raw/win-w2-lock-k4-unity27.txt` is
the first repeat's text output.

The script's terminal rows in `raw/switch-1.txt` to `switch-3.txt` are void (an earlier row had left the Dash open and
the terminal had no focus); `raw/switch-4.txt` is the valid run with its control.
