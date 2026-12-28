# UNITY-20261228-002: the verifier's reports, in its own words

An agent that had not written the change; read only, no machine operated. The implementer ran all rows.

## Look 1 (2026-12-28T11:37Z)

**VERDICT: PASS WITH CONDITIONS.** The code change is right and I could not break it. All conditions concern the card and its evidence. No refusals. The card changed during my check (653bfdd1, lintian text); README line numbers refer to that version.

**1. The change**
- **Installed libICE (disassembled):** after an I/O error, `IceCloseConnection()` runs the watch procedures and frees the connection regardless of reference counts, unless a dispatch is still running. `iceProcessMessages()` calls it after dispatch, so clearing the flag first is correct.
- **False while live:** not found. The comparison leaves the flag alone when another ICE connection fails.
- **True while freed:** one theoretical case, already present before. If `SmcCloseConnection()` returned `SmcConnectionInUse`, `close()` (session.cpp:309) would keep `connected` true; from my knowledge of libSM, the SmcConn is freed even then. The new line 370 would then read it. I found no route there: `close()` is called only from `main.cpp:199` and from `dieCallback`, which then exits.
- **`IceProcessMessagesConnectionClosed`** is not handled. From my knowledge of libICE it needs a close already negotiated, so it should not arise while `connected` is true.
- **Write error seen before the read:** the connection stays allocated until `close()` or the next poll; both are safe.
- **Several connections:** `iceWatchFdHandle` is one static, so a second ICE connection overwrites the first one's handle. Old defect, neither caused nor cured here.
- **Side effect:** `getClientId()` now returns "" after the manager is gone. Its only users are the session plugin's save (needs a live manager) and its start.

**2. Backtraces**

They fit the cause but do not show it alone. Each shows one use inside `CompSession::close()` jumping to address 0. Neither shows the earlier close in `iceProcessMessages()`; that is inferred from the code, soundly, as I found no other path that frees the connection with the flag still set.

**3. Recount**

| Row | Raw file | Card |
|---|---|---|
| 1 before | old1, old2, stayold: SIGSEGV | 3 of 3, agrees |
| 1 after | new1–6, staynew: status 0 | 7 of 7, agrees |
| 2 | 2, 0, close; both sides | agrees |
| 3 | 107 / 1; session-code blocks 588 / 0 | agrees, see condition 3 |
| 4 | 0 ticks, window managed; both sides | agrees |

Not in the raw file: that the remaining access also occurs before the change, its cause (static options), and the identity of the two libraries. "2 of 571" cannot be checked from the card.

**4. Stand-in manager**

Fair for the central event: a registered client whose manager's socket closes. Not covered:
- SaveYourself or Die before the manager goes
- compiz told to end at nearly the same moment (the rows wait at least 2 s)
- a second ICE connection, or any plugin beyond core

**5. Build: clean**
- The log hash and all 24 binary packages, plus dsc, tarball, changes and buildinfo, match the manifest.
- Source commit and tree match `db5c11a`.
- 1439 of 1439 tests passed.
- The six hashes in `raw/` match.
- Package names and lintian errors equal those of +unity4.

**Conditions**
1. **README.md:16:** "Both dumps show this" is too strong. Say that they show the use after the close, and that the first close follows from the code. "One … the other" also reverses the file's order: the first dump (backtraces.txt:2–10) is the second close, the second (12–19) is `setRestartStyle()`. Name them.
2. **README.md:16–17:** the marks of freed memory and the reused transport part are not in `backtraces.txt`. Add the memory output or say it is not included.
3. **README.md:46, 48:** the old library under valgrind ended with status 0 (rows-1-to-4.txt:15), which the card omits. State it, or "3 of 3" looks selective. Also, rows.sh:22 counts valgrind report blocks, so write "reports of invalid access".
4. **README.md:52:** support the claim about the remaining access with the valgrind block from both runs, or mark it as an observation without a record here. UNITY-20261228-006 appears nowhere else in the repository's tracked files, so an outside reader cannot follow it.
5. **README.md:41:** name the libraries used in rows 1–4, with commit and hash. If they were not the packaged build, say so; the rows were committed at 11:15:35Z, before that build finished at 11:32:14Z.
6. **README.md:42:** no frames are recorded for the test-root crashes. Say so, or add one backtrace.
7. **README.md:27–28:** the libSM connection object and any previous identifier also stay unfreed, not only the session's own identifier. Harmless, but the sentence is incomplete.
8. **rows-1-to-4.txt:13–14:** the runs are called `ordold2` and `ordnew2`. Say what became of the first pair.

The PATCHES row (docs/PATCHES.md:792) is clear and points to nothing private. The manifest carries local paths under `/home/claude`; I saw nothing sensitive in them.

**Not checked:** the dumps, Launchpad pages, valgrind logs, libICE and libSM sources, and row 5 (owed).

## Look 2 (2026-12-28T11:38Z)

**VERDICT: PASS** for everything that can be judged now. Row 5 is still owed.

**1. Conditions:** all eight are met.
- Row 2's first pair is described correctly: both runs ended with status 0 and no restart style was written. That is confirmed only by the working files; `rows-1-to-4.txt` still lacks the pair.
- Both library hashes in the card match the `lold` and `lnew` libraries in the test root.

**2. Extract**
- The three reports are verbatim from the full logs, and both summary lines match.
- It shows what the card says. The block is allocated via `SmcOpenConnection()` in `CompSession::init()`. It is freed by `IceCloseConnection()` called from `iceProcessMessages()` (session.cpp:370, the old line), then read in `setRestartStyle()` from `CompSession::close()`.
- The counts agree: 107 and 1 reports. Of the 107, 106 name both `CompSession::close()` and the free in `iceProcessMessages()`. The other is the static-option report, the same one that remains after the change.

This closes my earlier point that the first close was only inferred, but for the test root. For the field dumps it remains an inference, and the card says so correctly.

**3. New wording:** nothing is materially wrong. Two optional corrections:
- **README.md:51:** "valgrind keeps freed memory apart, so both runs end with status 0" explains only the run before the change. The run after ends with status 0 because the freed connection is no longer used. The explanation itself is plausible, not measured.
- **README.md:30:** "a few bytes" is about 220 bytes in 5 blocks, going by the two heap summaries (55,462 against 55,685 bytes in use at exit).

**Open:** row 5 only. The memory reading of the first dump and "2 of 571" still cannot be checked from the card; it says the former is not included.

## Look 3 (2026-12-28T13:28Z)

PASS WITH CONDITIONS

compiz 1:0.9.14.2+25.10.20250930-0ubuntu3+unity5 (`db5c11a`). I found no fault in the package; both conditions concern the record.

**Confirmed**
- The six target hashes equal the builder's and the build manifest.
- Smoke before and after is identical.
- Five of five logouts: session ended, compiz gone, no new or changed crash file, no compiz crash in the journal count.
- SIGTERM is told honestly and explained correctly: `handleSignal()` only quits the main loop, and `main()` ends without a restart. Project records give the service as `Restart=on-failure`; I did not read the unit file. With SIGHUP, `main()` calls `execvp()`, so the process number stays.
- No rate is claimed.

**Conditions**
1. `gate/target-test.txt` says "compiz maps no deleted library", but the row 5 files show 39 to 41 deleted mappings in every session. Add the list showing what they are, or remove the sentence.
2. The unchanged process number and the shell on the bus do not by themselves prove the SIGHUP restart. The journal lines (plugins unloaded and loaded) are cited but not included. Add them, or say they are not included.

**Not carried by the raw files:** "0 of 59 packages", the clock comparison, the older crash report moved away, and the exit status after SIGTERM.

**Not checked:** the field rate (2 of 571), the dumps, Launchpad, real hardware.

## Look 4 (2026-12-28T13:31Z), on the two conditions of look 3

PASS. Both conditions are met, and the text says what the files show. Mappings: 39 `memfd:xshmfence` and 2 SYSV, no library; the list comes from a later session of the same build (pid 33623), so for the row 5 sessions it is a close
inference. Restart: the journal shows 26 plugins stopped and unloaded, then the same 26 loaded and started, all in process 29227. Service file: `Restart=on-failure` confirmed. Points without a raw file are now named as such.

## What was done with them

- Look 1: all eight conditions taken into the card.
- Look 2: the two optional corrections taken.
- Look 3: both conditions taken: `raw/deleted-mappings.txt` (no library among them) and `raw/row5-restart-journal.txt` added, the service file too; what has no raw file is named in the target test.
