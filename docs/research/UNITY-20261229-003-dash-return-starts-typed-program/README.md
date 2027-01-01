# UNITY-20261229-003: a Return in the Dash starts only what was typed

With UNITY-20261218-002 (LP: #1154364). Published 2027-01-01 in unity +unity34.

## The fault
When the service that searches the programs is slow, the rows on screen still belong to an earlier text. 300 ms after the Return Unity started the first of them, whatever had been typed.

## The change (unity, on +unity33 `830324c7`)
1. `2024aaab`: rows count for the typed text only when its first batch or the end of its search has come. Until then the Return is kept. While the search for a shorter text is still open, a batch counts only if its first row has the whole text in its name or program.
2. `5d249f65`: rows known to belong to a non-empty beginning of the text count too, if the first row has the whole text in its name or program. Without this every ordinary start would wait for the end of the search: in 30 of 30 whole names the last letter brought no new batch. The search for the whole name ended 0.51 s after it was sent (one look at ten names, no log kept), so the cost would be about 0.2 s; calculated, not seen in a build.

The program's file name is looked at beside the name because names are translated. Its ".desktop" and vendor part ("org.gnome.") do not count, as many programs share them.

## Measured on target-desktop-2, 2027-01-01
Before: published +unity33. After: test-only build with both commits, before the repairs listed under "After the review". Same scripts, Return about 0.1 to 0.2 s after the last letter. "Time" is from the Return to the start.

| Series | right before | right after | time before | time after |
|---|---|---|---|---|
| quiet, 30 | 30 | 30 | 0.20 to 0.24 s | 0.22 to 0.24 s, the first one 0.51 s (right after a start of the machine, which the series before did not have) |
| under load, 30 | 30 | 30 | 0.22 to 0.24 s | 0.20 to 0.24 s |
| service frozen 3 s, xterm/mines, 10 | 0 | 10 | 0.23 s | 2.75 to 2.76 s |
| service frozen 3 s, pluma/gucharmap, 10 | 0 | 10 | 0.22 to 0.24 s | 2.54 to 2.73 s |
| fast typing, 30 whole names | 30 | 30 | 0.15 to 0.20 s | 0.15 to 0.21 s |
| corrected slips 10, pause 10, same text again 6 | 26 | 26 | 0.16 to 0.21 s | 0.15 to 0.22 s |

"Frozen": the applications service was stopped and continued by the test script. Raw rows: `rows/`.

Service frozen for 6 s, 10 times after: 10 right, nine of them 5.73 to 5.76 s after the Return, when the service wakes up. The first came after 0.23 s: the Dash had opened with the last text, which was the same one, so its rows were already the right ones.

A Return at once after a fresh login (Super 9 to 15 s after compiz started, service not running before), ten logins after:
nine right, 1.10 to 4.86 s after the Return. At the fifth nothing started in 40 s: no search was sent, not even the empty one that the Dash sends when it opens. So the Dash probably did not open, and the rule was not asked. It did not come again in the next five logins; the cause is not known, and +unity33 was not tried for it.

Filters, applications page, "m" and the filter "games":
- filter clicked, back into the search field, Return: a game started 9 of 9 times (six times the filter's answer was probably there already; three times the service was frozen for 3 s, and the game started after 1.76 to 2.44 s).
- filter clicked, Return at once: the keyboard is on the filter button then, and the Return presses that (one try).
- Return, then a click on the filter while the Return is kept: nothing starts (4 times, in two of them with "mmm" or "mmmm" left in the field; that the Return was still kept is concluded from the times). A mouse click drops a kept Return on purpose; so it is in +unity33 too.

## After the review
Two holes found by reading, both also in +unity33, are closed in the second commit:
- the text was also found in ".desktop" and "org.gnome.", so "top" or "desktop" fitted every program;
- after "x", "xk" and back to "x" a late batch of "xk" could replace the rows that were held for those of "x".

Unit tests: 45 of 45; they need a display and are run by hand. Of 25 deliberate damages to the rule 24 are caught by a test. The other one, rows that are not marked as old when another text is typed, decides nothing any more since the second repair; the rule stays, it only makes some Returns wait.


## The final package, 2027-01-01 evening
unity +unity34 from the gate build, on the published stack with unity-greeter as the login screen. Raw rows: `rows/final/`.

| Series | right | time from the Return to the start |
|---|---|---|
| quiet, 30 | 30 | not counted, see below |
| under load, 30 | 30 | 0.22 to 0.24 s |
| service frozen 3 s, xterm/mines, 10 | 10 | when the service wakes up |
| service frozen 3 s, pluma/gucharmap, 10 | 10 | when the service wakes up |
| service frozen 6 s, 10 | 10 | when the service wakes up |
| fast typing, 30 whole names | 30 | 0.14 to 0.21 s |
| typed 0.2 s after Super, 20 | 20 | 0.14 to 0.21 s |
| corrected slips 10, pause 10, same text again 6 | 26 | 0.15 to 0.21 s |
| filter "games", back into the search field, Return, 9 | 9 | at once; service frozen 3 s: 2.01 to 2.49 s |
| a Return at once after a fresh login, 5 | 5 | 0.91 to 1.50 s |

That evening timers on the idle test machine ended late, without Unity too: a pause of 50 ms up to 0.38 s, with a busy processor at most 2.4 ms. So times of idle series are not counted, and the typing series in the table ran with an idle-priority loop that kept the processor awake. Two earlier rounds of it without the loop had the same programs, 76 of 76 each.

## Limits
- Among rows that all contain the whole text, the finished search might have put another one first. That was so before.
- A filter changed while rows are shown, then a Return before the answer: a row of the old filter can start. That was so before.

## Left out
Starting the applications service 40 s after the login, so that the first search need not wait about 2 s for it. An idea only, no code.

## Publication
Published 2027-01-01 21:04 UTC, snapshot unity-resolute-20270101-u34. Checked afterwards: gate/live-check.txt. Database backup before the repository steps: `~/backups/UNITY-20261229-003-20270101T210139Z`. Snapshot unity-resolute-20270101-u34 on the live unity-resolute-20270101-003; the difference is unity +unity34 with its packages and source. No new binary names. After the update a person has to log out and in again.
