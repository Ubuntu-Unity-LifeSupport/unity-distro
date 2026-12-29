# UNITY-20261223-013: notifications that wait for an answer

Status: built, not published. notify-osd 0.9.35+20.04.20191129-3+unity5
(`41a0cf2`), on top of +unity4 (UNITY-20261229-015).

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
  then Tab; Escape closes it. A key pressed while no button was chosen does
  nothing.
- The program's own buttons only, and a cross. A click on the text does what
  the program calls its default action, if it has one. A text of more than ten
  lines can be scrolled; then the title is the place for that click.
- Several are in one column. Those that do not fit wait; the lowest window says
  how many.
- One that is not urgent waits while a full-screen window covers the place. An
  urgent one is shown over it and takes the keyboard, as the dialog did.
- Right after it appears or moves it takes no click for 0.3 s.
- A program can update its notification many times a second; the buttons stay
  where they are.
- Only the program that sent a notification can replace or close its window.
- Each such notification has a number of its own now. Before, all of them had
  the number 0, and a program with two could not tell which one was answered.
- Pictures under the newer name `image-data` are shown, in bubbles too.
- Russian and Ukrainian texts.

## Limits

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
