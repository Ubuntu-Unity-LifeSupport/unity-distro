# UNITY-20261215-006: Design Challenger, round 2 (2026-12-19)

APPROVE

The revised card (commit 6496fc1) settles every blocking point from round 1: the design is now (b), removing the handler, the test plan says what each test shows, and the root cause is worded as "blocked on the default-context mutex". I found nothing blocking. Seven small fixes remain, all optional, which the card or the implementation can absorb without another round.

1. **The root-cause paragraph still states the self-deadlock as fact (README:46-48).** It says "waits for a mutex its own thread holds", but README:65-67 now hedges on who held the mutex. Change it to "waits for the default-context mutex, typically held by its own thread", so the FACT and INFERENCE paragraphs agree.

2. **"All rounds" overstates the evidence (README:69).** stress-S1-S2/ has thread dumps for only two rounds, S1-12 and S2-2. In both the gdbus thread is in `poll_schedule_timeout` with SigBlk 0. Say "in both captured rounds (S1-12, S2-2)".

3. **The invariant still describes the old design (README:21).** It says the SIGTERM "ends its main loop", but with (b) no loop ends; the process dies. Reword it to "a SIGTERM ends indicator-keyboard-service promptly whatever the main thread is doing".

4. **The card describes S3 two ways (README:18 vs README:111).** Line 18 says "under load" and line 111 says "otherwise quiet". Pick one: the input-source switching was the load, and "quiet" only meant the service had long finished starting.

5. **Test b needs the GLib debug symbols (README:160-163).** `g_main_context_check_unlocked` and `g_main_context_query_unlocked` are static functions, so the uprobe needs the libglib2.0 dbgsym package. bpftrace's `signal()` also needs `--unsafe`. Prefer `signal_thread()` if the installed bpftrace has it, so the signal lands on the thread that holds the lock. Write this into the test so whoever runs it doesn't have to find it out.

6. **Test a is stronger than the card says (README:157-159).** The only use of `Posix` anywhere in lib/ is line 1375. After the fix, the binary should have no `signal` import at all. Check that with `nm -D`. The `posix` vapi can stay in the build; nothing else needs changing.

7. **Process items for the commit, not design points.**
   - The changelog trailer date comes from `date -u`.
   - The PATCHES entry goes in the task branch, with its status set after publication.
   - The +unity5 version must also be the task_id gate's manifest version.

My review of the code and gmain.c from round 1 still stands; this round I read only the changed card and checked points 2 and 6.

Files checked:
- /home/claude/work/a/unity-distro-1215-006/docs/research/UNITY-20261215-006-indicator-keyboard-stop-hang/README.md
- /home/claude/work/a/unity-distro-1215-006/docs/research/UNITY-20261215-006-indicator-keyboard-stop-hang/evidence/stress-S1-S2/S1-12.threads.txt
- /home/claude/work/a/unity-distro-1215-006/docs/research/UNITY-20261215-006-indicator-keyboard-stop-hang/evidence/stress-S1-S2/S2-2.threads.txt
- /home/claude/work/a/1215-006/src/ik/lib/main.vala
