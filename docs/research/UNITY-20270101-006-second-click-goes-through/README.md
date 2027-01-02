# UNITY-20270101-006: the second click of a double click goes through the Dash

Published 2027-01-02 in unity +unity36.

unity +unity36, which also carries +unity35 (UNITY-20270101-005, a program pinned from an unusual place); +unity35 was not published alone.

## The fault
The Dash closes at the first click. A second click right after it pressed whatever lay below:
- program in the Dash: the button of the window below was pressed, 8 of 8 double clicks;
- close button of the Dash over a maximized window: that window was closed, 3 of 3;
- command page of Alt+F2: 9 of 9.

And with a file one click did nothing, so a double click was the only way to open it. Rows: `rows/before/`.

## The change (unity, on `496013ca`)
1. `0e30839d`: when the Dash or the HUD closes after a click, a small invisible window lies on that place for the time of a double click (400 ms, 11 by 11 pixels, twice that at scale 2) and takes the second one. The close button of the panel ignores a click that comes within that time after it has closed the Dash, the HUD or the spread.
2. `2bf303d0`: the default of `com.canonical.Unity double-click-activate` is false: one click opens files, folders and all other results. Whoever has set the key keeps the choice. Programs and the commands of Alt+F2 opened at one click before.

The time counts from the moment the Dash closes, for the close button from the release of the first click, so that a click that is held does not use it up.

nux has a connection of its own to the X server. compiz gets a press on the Dash or the HUD only while that is not the active window, so the presses are watched on both connections. The first version listened on compiz' side only: it was clean for the Dash as it opens, and let the second click through in the HUD (12 of 12) and after a click into the Dash's search field (9 of 9).

When the shell is loaded again within the same compiz, nux' connection ends and the small window with it; it is destroyed and made anew. Without that the protection was gone after a reload (6 of 6).

## Rows on target-desktop-2, 2 January 2027
The shell plugin built alone, on the published stack, while the code was still being finished: files with the code before the second connection was watched; Dash three ways, search field, held clicks and HUD before the repair for a reload; the long list and the reload after it; Alt+F2, spread and scale 2 with the final code. The package rows further down repeat nearly all of them on the final code. Times between the two clicks are 0.05 to 0.37 s if nothing else is said. Raw rows: `rows/plugin/`.

| Row | Result |
|---|---|
| program; Dash opened by Super, by the launcher's icon, by Super+A; as it is, search field clicked, keyboard first | 27 of 27 clean, one start each |
| close button, the same nine cases | window kept 9 of 9 |
| program, first click held 0.08, 0.25 and 0.50 s | 40 of 40 clean, one start each |
| close button, first or second click held | window kept 9 of 9 |
| entry of the HUD | 12 of 12 clean, run once each |
| close button of the HUD | window kept 8 of 8 |
| close button of the spread | window kept 24 of 24 |
| Alt+F2 | 9 of 9 clean, run once each |
| file, one click and double clicks, quiet and under load | 50 of 50 opened exactly once |
| three quick clicks on a program | 3 of 3 clean |
| program that opens full screen under the pointer | got no click, 3 of 3; in a fourth try it did not start |
| after the shell was loaded again | 6 of 6 clean |
| a click that is meant: 20 pixels beside, or a Return first | arrives, 3 of 3 and 2 of 2 |
| typing at once after the double click | arrives (once) |

A click at the same place 0.6 s later arrived 22 of 23 times. The one that did not was not seen again in 12 tries with the times measured (the Dash closed 11 to 40 ms after the shell had got the press); probably the Dash closed late that once.

In one run of 15 tries without a loop that keeps the processor awake the spread lost a window once. Repeated with the X server's own times: lost once in 20 tries, in exactly the try whose two clicks were 515 ms apart instead of 300, because a timer of the test machine ended late.

Scale 2: the small window is 21 by 21 pixels and lies on the press, as it should. The count proves little there, because the new window opens under the pointer and takes the clicks itself.

Unit tests: 20, 5 and 45 of three programs, all passed; they need a display and are run by hand. None of them covers the laying of the small window or the second connection, only the rows do.

## The final package, 2 January 2027
unity +unity36 from the gate build, installed over +unity34; the running library is the packaged one. Raw rows: `rows/package/`.

| Row | Result |
|---|---|
| program, three ways to open the Dash, three states | 27 of 27 clean, one start each |
| program, 0.05 to 0.37 s | 15 of 15 clean |
| program, held clicks | 40 of 40 clean |
| close button of the Dash, all rows | window kept 26 of 26; closed by a click 0.6 s later or more 6 of 6 |
| entry of the HUD; its close button | 12 of 12 clean; window kept 8 of 8 |
| close button of the spread | window kept 8 of 8 |
| Alt+F2 | 9 of 9 clean |
| file, one click and double clicks | 12 of 12 opened exactly once |
| file with `double-click-activate` true | one click nothing 2 of 2, two clicks once 2 of 2 |
| full screen program; typing at once | 4 of 4; arrived |
| a click that is meant: beside, after a Return, 0.6 s later | arrived 4 of 4, 2 of 2, 6 of 6 |
| drag out of the Dash twice, then double clicks | no small window left; 3 of 3 clean |
| after the shell was loaded again, twice | 6 of 6 clean |
| right click on a program or a file | starts nothing, as with +unity34 |
| UNITY-20270101-005: a program pinned from a file on the desktop, log out, log in | still pinned, starts at a click; the control from `~/.local/share/applications` is still pinned too, it was not started again |

The list of `scripts/smoke.sh` is that of +unity34. No new crash file, no failed unit.

## Known reports
Searched on 2 January 2027, after the code was written (it should have come first).
- The second click that goes through: no report found. Near: LP: #870844 and LP: #873100 (2011, fixed, other clicks on the panel); LP: #994765 (a double click starts a result twice, open since 2012; see "Limits").
- One click on a file does nothing: [issue 140](https://gitlab.com/ubuntu-unity/issue-tracker/-/work_items/140) of the Ubuntu Unity team, open since February 2026, no fix. It asks for the previews back; this change only opens the file.
- One click for a preview was made the default on purpose in 2013 (LP: #1209237), with the key to switch it off. The previews went in 7.7.0 (2023), and the default stayed.
- Newest versions looked at: 7.7.1+26.04.20260306-0ubuntu3 in Ubuntu and the team's `ubuntu/devel` of 21 April 2026. Neither changes this.

## Limits
- A second click more than 400 ms later is a click of its own. So is a third one later than that after the first.
- A second click more than 5 pixels away goes through, by the system's own measure of a double click.
- If the Dash takes longer than 400 ms to close, a second click that comes later than that opens the result a second time. For programs that was so before.
- Left as they are: an entry of a quicklist, the window switcher, a window picked in the spread. The Dash's "second tap" on a touch screen may be too far away.
- Not tested: real hardware, touch, a second monitor.

## Seen by the way
- A double click soon after a login started nothing in 4 tries during the work and in 1 of 12 on +unity34; none of the package rows shows it. Nothing reached the window below. The cause is not known; it did not come again in 15 first tries after a login (5 of them on +unity34). Perhaps the row script clicked before the result stood there.
- After the scale was changed to 2 and back in a running session, the Dash's rows stood 20 to 40 pixels lower than before. Not looked at on +unity34.

## Publication
Published 2027-01-02 04:23 UTC, snapshot unity-resolute-20270102-u36. Checked afterwards: gate/live-check.txt. Database backup before the repository steps: `~/backups/UNITY-20270101-006-20270102T041326Z`. Snapshot unity-resolute-20270102-u36 on the live unity-resolute-20270102-a02; the difference is unity +unity36 with its packages and source. No new binary names. It carries UNITY-20270101-005 as well. After the update a person has to log out and in again.
