# UNITY-20261223-013: notifications that wait for an answer

Status: published 2026-12-30. notify-osd 0.9.35+20.04.20191129-3+unity5
(`c104b04`), on top of +unity4 (UNITY-20261229-015).

A notification with buttons was an old dialog box in the middle of the screen,
with "Cancel" and "OK" beside the program's own buttons. It took the keyboard:
a space or Enter of somebody who was typing in another window answered it.

It is now a window in the look of the notification bubbles, below their place
at the edge of the screen.

## Who sees it

notify-osd does not tell programs that it can show buttons, before and after
this change. A program that asks first sends none and gets an ordinary bubble.
The window is for the programs that send buttons without asking, and for
notifications that ask to stay until they are closed. Unchanged on purpose:
otherwise every message of a chat program with a "Reply" button would become a
window that waits.

## What it does

- It does not take the keyboard. With the keyboard it is reached with Alt+Tab,
  then Tab; Escape closes it. A key pressed while no button was chosen presses
  nothing (Page Up and Page Down scroll a long text).
- The program's own buttons only, and a cross. A click on the text does what
  the program calls its default action, if it has one. A text of more than ten
  lines (fewer on a low screen) can be scrolled; then the title is the place
  for that click.
- Several are in one column. Those that do not fit wait; the lowest window says
  how many.
- One that is not urgent waits while a full-screen window covers the place. An
  urgent one is shown over it and takes the keyboard, as the dialog did.
- Right after it appears, moves or grows it takes no click for 0.3 s.
- A program can update its notification many times a second. The window grows
  with its text and does not shrink, so that the buttons, and the windows
  below, do not jump: after a shorter text there is an empty space above the
  buttons.
- Only the program that sent a notification can replace or close its window.
- Each such notification has a number of its own now. Before, all of them had
  the number 0, and a program with two could not tell which one was answered.
- Pictures under the newer name `image-data` are shown, in bubbles too.
- Russian and Ukrainian texts.

## Lost against the old dialog

- It could be moved by its title bar.
- It asked for attention at the Launcher icon.
- Its button "OK" sent the default action even if the program had named none.

## Limits

- An update that changes a button (a countdown in its label, for example) makes
  all buttons anew, and they take no click for 0.3 s. With such updates faster
  than that the window can't be clicked.
- Once a text was too long, only the title takes the click for the default
  action, also after a shorter text.
- A program that sends one more update after its window was closed gets a new
  window. The old dialog opened one more for every update.
- Orca says the title and the text again at each step from button to button.
- Two monitors: not run.
- The window of a program that has ended stays; its buttons only close it, as
  in the old dialog.
- 50 windows for all programs together; above that the program gets an error.
- With very many buttons (one row each from the fourth on) the lowest ones can
  be below the edge of a small screen.
- Codes for characters such as `&#39;` are shown as they are, as in bubbles.
- A change of the font size reaches an open window only partly.
- From memory, not checked: Chromium and Telegram choose the name of the
  picture by the version that notify-osd reports.

## Code

`debian/patches/0006-Show-notifications-with-actions-as-notification-windows.patch`:
`src/actions.c` in place of `src/dialog.c`; `CloseNotification` learns who
calls. `debian/applications/notify-osd.desktop` (hidden) gives the windows a
name and an icon in the switcher.

## Tests

`gate/target-test.txt` for the package itself. The rows on earlier test builds
are in `gate/rows-testbuilds.txt`.
