# UNITY-20261229-005: the signer's state no longer grows with every signature

Status: deployed 30 December 2026, 04:04Z (main `0626685e`). Code: `signer/signer_core.py`; tests: `scripts/tests/test_signer_old_files.py`.

## What was wrong

Each signed set was stored with all its index files, and each scheduled re-sign stored the same files once more. The state is one JSON file which every request reads and writes as a whole. On 2026-12-29 it was 410 MB, and requests of a publication ran into the client's limit of 120 s when the disk was busy.

## Who reads the stored files

Only the scheduled re-sign, and only those of the live set (`last_live.signed_key`). A request that is repeated reads the stored Release and signatures. Going back to an older snapshot sends the whole old index set as a new proposal and reads nothing old.

## The change

1. A re-sign stores no files in its own entry.
2. After a switch and after a re-sign the files of all sets are dropped, except those of the live set, of sets signed but not yet live, and of an adopted set (its Release is empty, so nothing else lists them).
3. This step never raises. If something is odd (the live set's entry is missing or has no files, an entry is not an object), it drops nothing and writes one line into the log: neither a switch nor a re-sign may stop because of it.

Every Release, which lists the checksums of the files, and every signature stay. What is given up: the signer can still show which content it signed when somebody brings the files; it no longer has the old files itself.
Sets that were signed and never went live keep their files until the next switch.

There is no conversion: the first re-sign or switch reads the old file and writes the small one. The code before this change reads the small file as well (test 07).

## Tests

14 tests; the state goes through the service's own store on a disk after each step, except in 10b and in part of 10. Tests 03, 06 and 07 read the code before this change from the git history.

| Test | What |
|---|---|
| 01, 02 | only the live set and signed, not yet live sets have files; Releases and signatures byte for byte |
| 03 | the refusals and their words are those of the code before |
| 04, 11 | an adopted set, with a re-sign and with a switch straight after it |
| 05 | back to an older content |
| 06, 07 | an old state is cleaned by the first re-sign; the old code works on the cleaned state |
| 08 | a crash before and after the file is renamed |
| 09 | a re-sign stores no files even when the cleaning does nothing |
| 10, 10b | odd states; a dictionary shared by two entries |
| 12 | the same request again after a re-sign: the stored signature, no new one |
| 13 | twenty re-signs: the file grows by the signatures only |

Ten deliberate faults in the code were tried by hand (files of the live, open or adopted set dropped, signatures dropped, no cleaning after a switch or a re-sign, emptied in place, a doubt that raises, and so on): each one fails at least one test. The Verifier (PASS) found one more that did not, a re-sign that stores its files again; test 09 is for it. It also compared the code before and after in 250 random runs of 40 steps: the same answers, the same stored fields except `files`.

## What the merge means for other branches

`signer/signer_core.py` is one of the publication tools, so after the merge `publish_aptly.py` refuses a task branch that has not merged main.

## On a copy of the real state

2026-12-29, 22:12Z to 22:14Z, on builder, with a throwaway key; the copy was removed afterwards. 168 sets, one of them adopted, no open approval. Each re-sign ran as its own process, through the service's own command.

| | Code before | This change |
|---|---|---|
| Size of the state after two re-signs | 424.5 MB | 8.8 MB |
| First re-sign (reads the large file in both cases) | 46.4 s, 825 MiB | 1.6 s, 825 MiB |
| Second re-sign | 28.2 s, 831 MiB | 2.7 s, 46 MiB |

The times depend on the disk, which other work used as well; the first run of all also had to read the file into memory. The new code writes 9 MB instead of 420, which is where the time goes.
In both cases every older Release, signature, date and approval and every other field were unchanged and two entries were new. With this change two sets have files: the live one and the adopted one. The code before then worked on the small state as well (1.8 s).

## Open

The day of the deployment.

## Deployment, 2026-12-30

Timers and service stopped 03:59Z, state copied, code merged, two re-signs by hand, service and timers started again 04:04Z.

| | Before | After |
|---|---|---|
| State file | 428.05 MB | 8.85 MB |
| Sets stored with their index files | 171 of 171 | 2 of 173 (the live one and the adopted one) |
| Re-sign | 28 s in the trial on a copy | 0.4 s for the second one, which reads the small file |

All older entries and all other fields were unchanged after the re-signs. The new signature was installed by the scheduled service at 04:03Z; `apt-get update` on both test machines: no error, no warning.
Not seen yet with the new code on the real state: a proposal, a signature and a switch of a publication, and a run started by a timer.
