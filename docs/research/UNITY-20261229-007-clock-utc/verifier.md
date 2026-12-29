# Independent verifier: UNITY-20261229-007, indicator-datetime +unity4 (`7c6418c`)

Verdict: **INCOMPLETE**. No blocking defect in the code, the tests or the build. Open are records: four groups of statements in the card have no record, one complete pass is left out of the table, and the cold start row is owed.
2026-12-29, about 17:45Z, on the builder. Read-only, no builds, no VM.

## 1. Code: no blocking finding
By reading `src/timezone-timedated.cpp` at `7c6418c`, unless a run is named.

| Path | Result |
|---|---|
| vanishes, no call out | asks again, counted, only while no zone is known |
| vanishes, call out | nothing; the failed call asks again. One retry for each departure in either order (`m_asking`) |
| NoReply, timeout, "masked", closed connection | asks again, then one warning when the 3 are used up |
| ServiceUnknown; name appears again | no retry, debug line only; asks, not counted, as before |
| PropertiesChanged with the value | zone set, no more retries |
| PropertiesChanged without the value | asks once; if that fails with a zone known: warning, old zone stays (as before) |
| destroyed with a call out | `gself` not touched, see below |

- Ask for ever: no. `m_retries` is never reset, 3 in all for one object. After an answer a departure asks nothing, so timedated is not kept running.
- Two calls can be out at once (appeared or invalidated during a call); the first to end clears `m_asking`. Worst case one retry too many. Harmless.
- Wrong for ever: only if GLib's zone is wrong as well and all retries fail; the next appearance of timedated still repairs it.
- Cancelled call: ran a small GLib program on a private test bus: answer already received, then cancel, then the main loop. Both a good answer and an error answer came back as CANCELLED. So neither branch uses a dead `gself`.
- Initialisation: default member initialisers run before the constructor body, wherever they are declared. The watch's callbacks come from the main loop, not from inside the constructor. `get_local_timezone()` is static.
- `g_time_zone_get_identifier` needs GLib 2.58; the package asks for 2.35.4 (debian/control) and 2.36 (CMakeLists.txt). The build used 2.88.0. F6.
- Listeners (timezones-live, clock-live, locations-settings, planner-range, engine-eds) read the value at construction and on each change; none compares with "Etc/Utc". A right start value saves one reload. With a TZ like ":Europe/Kyiv" or a path that text is the location's name until timedated answers (for good without timedated). Cosmetic.
- TZ statements of the card: repeated with GLib 2.88.0, all six forms as the card says. /etc/localtime as a plain file: not repeated.

## 2. Tests: pass
- sbuild log lines 9251-9252 `DefaultTimezone` OK, 9277-9286 `TimedatedLeavesFirst` OK (service activated twice, as intended), 9292 test 17 passed.
- They test what the card says. Not covered by a unit test: the retry from `on_timedate1_vanished()` with no call out (the test's service leaves on the call, so the failed call retries). F5.
- Temporary directory, service file and marker are removed after the bus is down. TZ is unset, not put back to an earlier value; harmless in the build.
- `TimedatedLeavesFirst` proves nothing on a machine whose own zone is Europe/Kyiv, as the start value is then already right. In the build it needed the second activation.

## 3. Build: pass
- Manifest: source commit `7c6418c3...`, tree `241ffb33...` = `git rev-parse 7c6418c^{tree}`. sha256 of the log and all 6 artifacts equal the manifest. Four changed files in the tar.gz equal the commit.
- `build/` is not committed yet. `Status: successful`; 29 of 29 tests passed (line 11837). No compiler warning in the changed files.
- `Lintian: fail`: one error, `malformed-debian-changelog-version` (line 13999); +unity3's log has the same one.

## 4. Counts, from gate/rows.txt
| Card | Record |
|---|---|
| +unity3 6 of 72 | 4 + 2, lines 8 and 11. A third complete pass, 5 of 36 (line 30), is left out: F2 |
| retry only 1 of 72 | 0 + 1, lines 41 and 43 |
| +unity4 0 of 144 | lines 17, 19, 81, 82; deb `25c8928c...` = manifest |
| about 28 s, 2 looked at | lines 48 and 57 (60 tries, 2 wrong) |
| 36 restarts, 10 to 80 ms, every 2 ms | 36 fits; the arguments are not recorded |
| +unity4 first label right, 3 of 3 | lines 76, 78, 79 |
| Tokyo, New York, back; after timedated's end; masked with 1 warning; ordinary login | lines 85-90, 94, 100, 99 |
| +unity3 first label UTC, 3 of 3; "40 to 50 ms" | **no record** |
| +unity3 a wrong clock lasts "for good"; "watched for two minutes" | **no record** |
| +unity3 cold start right, 1 of 1; "20 s before the clock started" | **no record** |
| 14 s after a login, 15:08 for 17:08 | **no record** |

## 5 and 6. Claims and public text: findings
- F1 (medium) The four "no record" rows above. Add the output or say "log not kept", as the card does for the old-source test.
- F2 (medium) The left out pass: `rows.txt` says only passes without the line "36 restarts" are not counted, but the +unity3 pass of 16:38Z has that line. All complete passes: 11 of 108. The omission makes +unity3 look better, not the fix.
- F3 (low) "for good" (card) and "for the whole session" (changelog, PATCHES) say more than two minutes of watching. By reading it is so until something starts timedated again, as the card's own text says.
- F4 (low) "Failed to parse bus message: Connection timed out" stands in two of the four +unity4 passes (lines 18, 80) and is not explained in the card.
- F5 (low) Name in the card: the vanished-without-a-call path has no unit test; ServiceUnknown is not asked again.
- F6 (low) Raise the GLib minimum to 2.58 at the next change. No effect in resolute.
- F7 (low) Names in tests/: `rest.sh` calls `~/p4/first.sh` (here `first-label.sh`), `tzfine.sh` names a `tzrace.sh` that is not here.
- F8 (low) The sentence in the UNITY-20261223-008 card ("seen once") names no record; "crash" or "segfault" is in no other .md, .txt or .log file of that directory.
- Owed and named by the card: cold start with +unity4; the second unit test against the old source (by reading it would fail there: start value "Etc/Utc").
- Public text: no personal data beyond what docs/ already has (maintainer address, test-VM names), no quoted correspondence, no security recipe.

Not checked: the test machine and its package set; Ayatana's code and the Launchpad bug (no network); the old-source run; the "retry only" deb `ead93d84...` (no manifest); how the cause shows in a real login.
