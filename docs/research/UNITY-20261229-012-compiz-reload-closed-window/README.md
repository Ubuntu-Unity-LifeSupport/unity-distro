# UNITY-20261229-012: compiz crashed when its plugins were reloaded just after a window had been closed

Package: compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity6, on +unity5 (`db5c11a`). Published 2026-12-29T22:07:12Z (snapshot `unity-resolute-20261229-012`); live check: `gate/target-verification.txt`.
Commits: `211583f` (the change), `0c59fb1` (changelog).

## What the user sees

The desktop disappears for some seconds and starts again, sometimes with a crash message. It needs two things together: a window is closed, and while its closing animation still runs the graphics mode or the list of plugins changes.
**The packages published before did it** (compiz +unity5 with unity +unity31): in both rows in which the reload fell into the animation compiz crashed. For these rows the closing animation was set to 2 s; the ordinary one lasts about a tenth of a second.
With the ordinary animation it is a matter of luck. With a test build of the coming Unity it happened in 2 of 3 series, at the 2nd and the 9th switch, and not once in 24 switches of the third.

## Cause

1. A closed window goes from compiz' list of windows to its list of destroyed windows. The animation plugin holds it there until the closing animation is over.
2. When the list of plugins changes, compiz takes plugins from, and gives them to, the first list only (`_finiPluginForScreen` in `src/plugin.cpp`, `allocPluginClassIndex` and `freePluginClassIndex` in `src/window.cpp`). The closed window keeps its old plugin objects and its old number of slots.
3. Then one of two things happens:
   - The closed window is deleted, and every plugin of the new list looks for its object in it, past the end of the slots. The first dump shows this: slot 17 asked for in a window with 17 slots, 0 to 16 (`measure/stacks.txt`).
   - The object that was left over keeps the plugin's number in use, so the slots of the open windows are not cleared either, and they point to objects already freed. Any handler can crash on that. The second dump, in the fade plugin right after the reload, fits this; the way there is read from the code, not seen in the dump.
4. The low graphics list has no animation plugin. A window held at that moment is not let go by anybody, so by the code the crash can come long after the window was closed.

The code is upstream's; none of our earlier changes touches these places.

## Known elsewhere?

Not fixed, looked up on 2026-12-29. Ubuntu has the same version up to its newest series, upstream's master ends at 2025-09-30 and has the same code. Debian carries only the older 0.8 branch, which was not looked at.
Reports with the same function on top of the stack, without a patch: [LP #1039668](https://bugs.launchpad.net/bugs/1039668) (2012, "Just setting up CCSM"; same three frames as our first dump) and [LP #1397667](https://bugs.launchpad.net/bugs/1397667) (2014, "when playing with plugins"). Both people were changing plugins. Whether a window had just been closed there is not known.
[LP #1193596](https://bugs.launchpad.net/bugs/1193596) (fixed) is about unloading plugins too, but does not cover closed windows.

## The change

compiz reloads its plugins in one place, at the start of `PrivateScreen::processEvents()`, before it reads an event. Just before that, the closed windows are now let go: every hold on them is dropped, as compiz already does for a window whose number is used again, and they are deleted while all their plugins are still loaded.
While such a window is deleted, the animation plugin gives its hold back once more. The counter then goes from 0 to -1 and `destroy()` returns, because it is not 0; so nothing is deleted twice. This relies on the counter being signed, as it already does on the older path.
What the user can notice: a closing animation that is running at that moment ends at once.

The other way, to visit the closed windows in the three places as well, was looked at and dropped: plugins would then be made for windows that no longer exist on the server. Design and review: `DESIGN.md`, `REVIEW.md`.

No unit test: compiz' tests replace the screen by a stand-in without real windows, and this needs a real window with plugin data and a connection to the X server.

## Build

`0c59fb1`, built on 2026-12-29, 20:02Z to 20:17Z: 1439 of 1439 tests passed (`build/`). The 24 binary packages have the same names as those of +unity5; none is new. Lintian ends with "fail", as for +unity5.

## Measured

Test machine target-desktop-2 (VirtualBox). "Reload" means that the journal shows compiz stopping its plugins (`raw/reload-journal.txt`; in the rows "before" with the test build it follows from the crash); a row without one tests nothing and is not counted.
The published Unity carries out only some of the switches of the graphics mode (UNITY-20261229-006), so most rows ran with a test build of the coming unity +unity32, which carries out each one. compiz is the published +unity5 in "before" and the build above in "after".

| Row | Before | After |
|---|---|---|
| 1. A closing animation of 2 s and a switch of the graphics mode during it; published Unity | 2 reloads, 2 crashes (a third row had no reload) | 40 switches, 6 reloads, 0 crashes |
| 2. The same with the test build of Unity: to low graphics, back, a new window | 3 of 3 crashed | 0 of 6 crashed, two reloads in each, the animation plugin leaving the list and coming back (journal shown for two of them); closed windows still kept after each reload: 0 |
| 3. A plugin that stands after the animation in the list leaves it and comes back, closing animation of 2 s | published Unity: 2 reloads, both ended in a crash | test build: 6 reloads, none crashed; the animation plugin stayed loaded |
| 4. The ordinary animation, a window closed and a switch 0.05 to 0.2 s later, test build | crashed in 2 of 3 series: at the 2nd, at the 9th switch, not in 24; two single tries more did not crash (reloads not counted there) | 0 of 120 switches, 120 reloads |
| 4a. Three windows closing at once (2 s animation) and a switch, test build | not run | 0 of 10 |
| 4b. A window closed, a switch, and a new window that gets the same number from the X server, test build | not run | 0 of 5, two reloads in each |
| 4c. 100 switches without closing a window, test build | 0 of 100, 99 reloads | 0 of 100, 100 reloads |
| 5. A closing animation with nothing reloaded (set to 9 s to be seen) | not looked at | the window is still fading after 2 s and gone after 12 s (`raw/closing-2s.png`, `closing-over.png`; the pale screen is the flash of the screenshot program) |
| 6. What the session offers its user (`scripts/smoke.sh`), published Unity, new login | `raw/smoke-before.txt` | equal but for one line: a crash window of apport, open before because of row 3, is gone |

The published Unity reloads the plugins at some of the switches only, and how many differs from run to run: of 40 switches without a closed window 14 and 6 with the new compiz, 0, 16 and 8 with the old one (`raw/published-forty-no-window-closed.txt`, `published-forty-old-compiz-again.txt`). So there is no sign that the new compiz changes this, and the code says that it cannot: the new lines run only when the plugin list is already marked for a reload, and do nothing when no closed window is left, so they cannot cause one. Fifteen more single tries of row 1 and one of row 3 on it had no reload at all and are kept as void rows; one try was broken off.

Rows 1 to 4c are a direct count, not a rate: how often it happens to a person was not measured.
Before the repair, the count of closed windows could be read in none of the rows that crashed. In the published row without a reload it was 1, a window whose animation was over and that waited for the next event; that is normal.

The number of closed windows still kept was read from the running compiz with gdb. The design also planned to count a line of compiz' log about a plugin number stored twice; the old build never wrote it, so that row was dropped.

## Release

Database backup before the repository steps: `~/backups/UNITY-20261229-012-20261229T220146Z`, 15 files, equal to the live one, list sha256 `3e4df00cf6593df60e9a21f4e323f8607db32bc9e36a0b9083e4b0573464f8ee`. Snapshot `unity-resolute-20261229-012`, made on the live `unity-resolute-20261229-007-r2`: the 25 records of this build added, nothing removed or changed (`gate/snapshot-diff.txt`).

## Not covered

- Main loops inside other libraries while a plugin loads: a window destroyed in that moment would be left out again. None was found in compiz or in Unity; other libraries were not looked at.
- An earlier crash of the same day in the workarounds plugin (`getFixedWindowType`), without a dump, probably has the same cause.
- Real hardware.
