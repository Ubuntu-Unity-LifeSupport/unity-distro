# Verifier: UNITY-20261225-008

Round 1: INCOMPLETE (records and missing rows; no finding against the fix). Round 2: PASS WITH CONDITIONS, then PASS
after the card corrections (commit 40cf23c). Review status REVIEWED: the verifier operated no VM; all rows from the
test machine are the implementer's.

## Round 1 (2026-12-25)

INCOMPLETE. Confirmed by its own recount: 96 `XUngrabKey` and 96 `XGrabKey` calls inside the function at each of 65
Super presses before, none after; 200 of 200 presses received; the hashes of the installed files equal the build
manifest; the patch touches `EnsureSuperKeybindings` only. Asked for: the plain Super tap resolved with a larger row;
the Shift and keypad variants pressed or listed as owed; the design's layout rows and the lock by idleness run or
listed; "every Super shortcut" dropped; several inaccuracies in the card corrected.

## Round 2 (2026-12-26)

PASS. Recounted by the verifier:

- Plain Super tap without a tracer, from the pictures: 108 of 120 on +unity28 (29, 26, 28, 25 of 30), 112 of 120 on
  +unity29 (30, 29, 26, 27 of 30). The picture rule gives 0.0000 or 0.155 on every picture, nothing in between, so
  the 0.05 threshold neither hides nor invents a miss.
- With the key-only kernel probe, paired from the traces independently of `tests/tapkeys.py` (60 press and release
  pairs per build, no other key during a hold): +unity28 one miss, held 457.8 ms, 59 of 59 under 250 ms opened;
  +unity29 six misses, held 251.7 to 431.3 ms, 54 of 54 under 250 ms opened; the longest hold that opened the Dash
  was 222.2 and 219.8 ms. unity's limit: `super_tap_duration(250)`, compared with X event times.
  Limits: the 20 misses of the rows without the probe have no hold time; the 1 against 6 is confounded with the
  test machine's load right after a login.
- Shift and keypad variants: before 6, 4, 6 of 6 (keypad 4 at 0.05 s 1 of 3), after 6, 6, 6 of 6; Super+5 6 of 6 on
  both. In the raw traces +unity28 makes 8 ungrab and 8 grab calls per press for the keypad key's code (83);
  +unity29 makes none for any key except Escape.
- The 33 lens rows on +unity29: 0 differing from the +unity28 read; the picture reading rerun gives the same file.
- Lock by idleness: three runs on each build locked, unlocked with the password and stayed unlocked.
- "Run and owed": all 18 design rows are listed, none said "run" that was not; every file the card names exists.
- Conditions, met in 40cf23c: the "Not tested" line of `gate/target-test.txt`; +7 -4 by numstat; the unprobed
  misses said to be inferred; the key code note; what else was not run.

Not covered by anyone: a real keyboard, a stock Ubuntu system, two monitors, a session open for days.
