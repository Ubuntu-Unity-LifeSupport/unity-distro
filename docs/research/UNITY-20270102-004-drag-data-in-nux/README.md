# UNITY-20270102-004, -009, -010: nux takes the wrong data for a drag, and loses a second drag

Published 2 January 2027, 10:13Z: nux 4.0.8+18.10.20180623-0ubuntu15+unity4. All three are in `NuxGraphics/GraphicsDisplayX11.cpp`; only unity uses this library.

## What a person meets
With the published unity hardly anything: its launcher takes no drop, and after a drop into another window the Dash closes.

**With a launcher that takes drops (UNITY-20261223-011, not published):**
- Two programs are dragged out of the Dash onto the launcher one right after the other; the second drag often ends by itself (UNITY-20270102-004).
- A program has been pinned by dragging. The next thing dragged over the launcher from a Qt program counts as that first program, and so on until a drag leaves the launcher without a drop. A text file opens a gap, and the drop pins the old program (UNITY-20270102-010).
- A long list of files is cut off after 40000 bytes, in the middle of an address (UNITY-20270102-009). Step 1 of the dragging takes one file only and does not meet it.

## Cause
- **-004:** after a drop the source waits a second for the answer and then ends the drag. This timeout was never cancelled, so it ended the next drag.
- **-010:** a source may refuse to give its data. nux did not look at that, and it never deleted what the last source had given. So it read the data of the drag before. Qt refuses when it is asked with an old time, and nux asked with the time of the last drop, as nobody tells it that a drag is over after a drop. In the same way an answer that came after nux had given up waiting (2.5 s) could be taken for the next one (by reading and by the test, not seen in unity).
- **-009:** the data were read once, 40000 bytes, and the rest was ignored.

## Repair
- `dnd-cancel-drag-end-timeout.patch` (`f73cdb1`): the timeout is cancelled when the drag ends, when another starts and when the display goes; an answer that comes after the timeout no longer ends a drag that is still held.
- `dnd-read-the-whole-data.patch` (`91b3a2f`): waiting answers are thrown away before asking; a refusal is "no data"; the property is deleted after reading; the time is reset when a drag enters; the data are read to the end, up to 4 MiB. Data that a source announces in pieces (INCR) are "no data": nux cannot collect them, and used to take the announcement, a number, for the data.

Ubuntu's newest nux, 0ubuntu16 of 21 December 2026, has the old code in all these places.

No header and no exported symbol differs from +unity3 (`rows/abi.txt`), so nothing has to be built again.

The unity that takes drops depends on this version.

## Tests
Five new ones in `gtest-nuxgraphics`, run in the package build: whole data up to 300000 bytes, too large, refusal and pieces after good data, a late answer, the time after a drop. They have a source with a connection of its own.

On the old code the first four written all fail (`rows/control-tests-on-the-old-code.txt`): the data of the first drag come back after a refusal, and the announcement of pieces comes back as three bytes of rubbish. The one for the late answer came afterwards and has no such control.

## Rows on target-desktop-2, 2 January 2027
The unity of UNITY-20261223-011 as a trial plugin on +unity37. Before: nux +unity3, after: the package +unity4.

| row | before | after (the release build) |
|---|---|---|
| first drag of all, Qt 5, marked.desktop | right | right |
| a program file dropped from Nemo, then Qt 5 with another one | the file of the drag before, twice | the right one |
| the same, then Qt 5 with a text file | gap, the old program pinned, twice | no gap, refused, nothing pinned |
| once more Qt 5 | the old file | the right one |
| the same four with Qt 6 | as Qt 5, the first one too | all right |
| second drag out of the Dash 0.3 s after a drop on the launcher | lost in 1 of 2 | there, 3 of 3 |
| the same after 0.1 to 0.2 s | lost, 2 of 2 | lost, 7 of 7 (trial build) |
| a file from the Dash into a folder of Nemo | copied, 2 of 2 | copied, 2 of 2 |
| two drags out of the Dash into a Qt window that is busy for 6 s over the first | | both arrive, 2 of 2 |
| 600 and 4000 files at once over the launcher | | refused, one file after it is pinned |

Outputs: `rows/qt5-before.txt`, `rows/release-build-drags.txt`; of the trial build, `rows/after-trial1.txt`, `rows/others.txt`. In a test some hours earlier the second drag had been lost in 3 of 3 at 0.1 and 0.3 s.

With the published unity, +unity36 and +unity37, on the release build: login, Dash, launcher, HUD, a file from the Dash into a folder, one lock and unlock; the smoke list as before. Back to +unity3 and forward again with +unity36. All in `gate/target-test.txt`.

Crash files of compiz from between two series before 08:40 UTC of 2 January were not kept; the log of apport has none that is not known.

## Limits
- A second drag out of the Dash within about 0.2 s is still lost. nux takes no press before the first drop is answered; whether that is the reason was not looked into. No hand is back in the Dash so soon.
- While a target has not answered, for a second at most, a press in the Dash does nothing (by reading, as before).
- A source that announces pieces starts to send the first when the announcement is deleted, and then waits in vain until its own time limit.
- An answer that comes between a request and its own answer cannot be told from it.
- Lists that GTK sends in pieces, from about 256 KB on (from memory), are refused.
- An answer to a first drag that comes after the second has been dropped on the same window can still end the second a little early (by reading, as before).
- The timeout has no unit test, the row shows it. That a late answer could end a held second drag is by reading; the row with the busy window did not show it with the code before that change.

## Publication
Published on 2 January 2027 at 10:13Z. Live check: `gate/target-verification.txt`. Database backup before the repository steps: `UNITY-20270102-004-20270102T093120Z`. Snapshot unity-resolute-20270102-n04 on the live unity-resolute-20270102-a04; the difference is nux +unity4 with its packages and source. No new binary names. After the update a person has to log out and in again.
