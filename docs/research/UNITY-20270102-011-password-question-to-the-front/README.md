# UNITY-20270102-011: the password question of a drive is hidden, and its icon does nothing

Not published. Meant for the unity after +unity38, together with UNITY-20270102-013 and -014.

## What a person meets (up to +unity38)
A drive with a password is clicked in the Launcher, and the question for the password comes. It gets behind another window or stays on another workspace. A click on the drive's icon then does nothing. The question can be found in the Launcher and in Alt+Tab, but only as a "?" without a name (`pictures/hidden-switcher.png`). Until it is answered the file manager cannot open the drive either: "already pending" (`pictures/nemo-refused.png`).

## Repair
`a66dd13b`, on top of UNITY-20270102-006 (the same change is `9f2d84c6` in the source of the next unity):
- While a drive is being mounted, a click on its icon brings the question to the front, with the time of the click, so that it also gets the keyboard.
- `1c6d8958`: so does a click when the question came from files dropped on the icon. That case is by reading and by a test, not seen on a machine.
- The question has the name of the drive as its title.
- The icon stops being "starting" as soon as the question is there; before, it ignored clicks for half a minute.

GTK does not give the window of the question away. Unity looks which windows of its own process are made while this mount operation handles its own signal. Only if it is exactly one, it is raised and named. Questions of the keyring or for administrator rights are not touched: they belong to other programs.

## Tests
Two new tests for the icon, by hand with a display. The first fails with each of three parts taken out (`raw/mut.txt`), the second without `1c6d8958` (`raw/mut2.txt` in the card of -014). Finding the window has no unit test, only the rows, and a small GTK program that showed the principle (`raw/ownwin.txt`).

## Rows on target-desktop, 2 January 2027 (trial plugin, a plain build of this commit, not a package)
| row | before | after |
|---|---|---|
| question behind a maximized window, clicked after 60 s | nothing (+unity37, twice) | to the front, with the keyboard |
| clicked after about 10 s; clicked while it is in front | not run | to the front; stays, and a half-typed password too |
| question minimized | not run | back in front |
| question on another workspace | not run | goes there, question in front, in the second of two tries; in the first the click did nothing, cause not looked for (`raw/ws1.txt`) |
| session locked, keys and a click where the icon would be | not run | nothing moves; after unlocking a click works |
| 50 clicks of 80 ms, each cancelled | | 48 questions; the two lost clicks had lasted 252 and 473 ms by the X server, which is UNITY-20270102-013 |
| the rows of UNITY-20270102-006 again | | 8 of 12 clicks with a question (`raw/owed-011.txt`). The length of those clicks was not measured; the row above makes -013 the likely cause. The other rows as there |
Each once unless a number is given. `raw/`, scripts in `tests/`.

## Limits
- A question that is not for a password (a choice, or "these programs use the drive") is not raised, by reading.
- In the Launcher the icon of the question is still a "?"; its name is seen in the title and in Alt+Tab.
Not tested: two drives at once; several monitors; real hardware.
