# UNITY-20261226-004: unity-greeter as the login and lock screen

Status: published 2027-01-01. unity-greeter 25.04.1-0ubuntu1+unity3.
(+unity2 was built and tested, but never published.)
The switch itself is a package of its own, released after this one:
ubuntu-unity-settings 22.10-0ubuntu5+unity1 (UNITY-20270101-003).

The login screen and the lock screen become Unity's own again: the list of
users on the left, the wallpaper of the chosen user, the panel at the top.
Until now Ubuntu Unity used lightdm-gtk-greeter.

unity-greeter +unity3 alone switches nobody to another login screen. Who uses
unity-greeter already gets the new version at once.

## What a person sees

- **Keyboard layouts.** The panel shows the short name of the layout, "En" or
  "Ru"; before, it had only a globe. The layouts of the chosen user are set,
  the first of the list first. Super+Space or the menu changes them. The
  layouts of the system follow, with room for four in all.
- **Larger text.** "Large Text" in the accessibility menu. The choice is kept.
- **The password field is there from the start.** With several users it was
  often missing: it was there in 6 of 20 starts before, in 20 of 20 now.
- **Several questions or messages** at a login are all shown.
- **The session chooser** closes with Escape and after every choice.
- After another user is chosen, wait for the password field before typing.
  What is typed in the first half second is lost, as in Ubuntu's version.

- **The start is slower.** In three cold starts each of a slow virtual machine
  the password could be typed 18 s, 18.5 s and 35 s after unity-greeter was
  started, 14 to 15 s with lightdm-gtk-greeter. At least 4 s of it is the wait
  for unity-settings-daemon, which Ubuntu's version has too.

## If the login screen itself fails

lightdm-gtk-greeter stays installed and takes over by itself: within some
seconds after a crash, after about two minutes if unity-greeter never
appears. A locked session stays locked and as it was. The next start of the
computer tries unity-greeter again.

After such a failure at a lock, look at the name before you type: the other
login screen may offer another user, because LightDM does not tell it whose
session is locked.

The two minutes count only while the login screen is in front. Who opens a
text console just as the login screen starts can stay there. (In +unity2 a
console opened in the first 0.2 to 0.4 s was taken away after two minutes.)

If both fail, the text console stays usable: new tries come after 30 seconds
and then every 5 minutes.

`unity-greeter-starter` does this. It starts unity-greeter, waits for the sign
that its window is there, and keeps a small record for the present boot. It
opens no session and knows no password.

## Known limits

If the system is slow to tell the login screen your layouts, they can change
while you are already typing. The password is then refused; type it again.

On a computer with two large screens the mouse pointer was bigger on the login
screen than in the session (pull request 1 of our unity-greeter, for Ubuntu's
version). Our test machine does not show it: there the pointer has its right
size one second after the start at the latest. Not repaired.

## What is no longer there

The choice of the language on the login screen. It is in System Settings,
Language Support. A language chosen on the old login screen stays: LightDM
keeps it in the user's account and sets it at every login, whichever login
screen is used (by reading, and seen at an automatic login, where no login
screen runs).

## Tests

One virtual machine, 1280x800. Rows of 26 to 29 December 2026 ran on earlier
test builds, those of 1 January 2027 on the final code but for one condition,
with lightdm +unity5 and light-locker +unity10. The final packages themselves
had a short round on 1 January 2027: see the second table.

| What | Runs | Result |
|---|---|---|
| Login screen ends or crashes at a login | 10 | the other one after 4 to 7 s; a wrong password is refused, the right one opens |
| The same at a lock | 17 | the other one after 3 to 7 s; the session stays locked |
| Login screen never appears | 5 | the other one after 123 to 130 s |
| Lock, wrong password, right password | 5 | refused, then opens in 0.2 s or less |
| Return to the locked session by the key of its console (Ctrl+Alt+F7) | 12 | login screen in front again after 1.6 to 1.9 s, never open |
| Two users, switch at the lock | 2 rounds | each session opens only with its own password |
| LightDM stopped at the login screen | 10 | 0.1 to 0.2 s |
| Two questions, or two messages, while the list still moves | 3 and 5 | all inside the box |
| Keyboard plugged in, also in the middle of a password | 5 cases | layouts, active one and Super+Space stay |
| Automatic login, then log out | 1 | no login screen before the session; it comes after the log-out |
| Scale 2 (HiDPI) set by hand | 1 | all twice as large, nothing cut off; logo and session icon a little soft |
| Two monitors, in the program's own test mode | 1 | a wallpaper on each; the box follows the pointer and keeps what was typed |

The final packages (unity-greeter `f5bf558`, ubuntu-unity-settings `934e456`):

| What | Runs | Result |
|---|---|---|
| unity-greeter alone: login screen, login | 1 | still lightdm-gtk-greeter, login as before |
| With the settings package: login | 1 | unity-greeter by itself, session opens |
| Lock, wrong password, right password | 2 | refused, then opens in 0.09 and 0.15 s |
| Return to the locked session by its console key | 1 | login screen in front again after 1.9 s, never open |
| Login screen crashes at a lock | 1 | the other one after 6.2 s, session stays locked, opens with its password |
| Text console opened just as the login screen starts, 154 s there | 1 | left alone; on the return the login screen, its password works |
| Login screen hangs before its window, in front | 1 | the other one after 129 s, its password works |
| Cold start of the whole machine; ordinary restart | 4; 1 | unity-greeter with the password field, login |
| Former login screen chosen by hand, and back to automatic | 1 | each in place from the next login screen on |
| Settings package removed (ubuntu-unity-desktop goes with it), installed again | 1 | lightdm-gtk-greeter, then unity-greeter |
| Both packages back to the published versions | 1 | lightdm-gtk-greeter, as before |

Tests that run in the package build: 48 of the starter, 41 of the layouts, 11
of the login.

## Not tested

- Real hardware, real second monitors, monitors of different scale.
- Whether a HiDPI screen sets the scale by itself.
- What a screen reader really speaks.
- Xubuntu and Ubuntu Unity installed together.
- Several seats at one computer.
- Larger text was looked at in pictures only, a few times.
- The package's older test program stops in its first test, because the build
  has no icon theme. It tests nothing at present.

## For developers

The login box asks for a new layout when its content changes. A first version
asked only once for each height; that suppressed requests that were needed,
seen only when the font was changed 24 times in a row.

## Who did this

The work on this package is done by AI agents (Claude); the project owner
supervises it and decides what is released.
