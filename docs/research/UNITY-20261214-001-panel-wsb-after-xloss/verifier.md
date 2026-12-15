# Verifier, UNITY-20261214-001, unity-session 49.4+unity7

**Who.** An ephemeral general-purpose subagent following `.claude/agents/adversarial-verifier.md`. It was read-only and
had no VM access.

## Round 1: INCOMPLETE (REVIEWED), source 73f158e, build build-unity7

**Confirmed:**
- **Diff against the DC round 3 conditions:** quoting, placement after the stop, the `[ ]` PartOf test, the comments.
  `sh -n` passes.
- **Boundary:** no unity lockscreen, lock-guard or unity7.service.in paths are touched.
- **Build:** all hashes match, the tree hash equals 73f158e, and the deb's files are byte-identical to the commit.
- **After the fix:** 20/20 closed; 0 restarts, 0 start-limit-hit, 0 bamf timeouts. The Verifier recomputed the bamf
  timing itself: 1.19-4.97 s.
- **The two stop timeouts** are as described.
- **The zeitgeist "can the change reach it" claim:** confirmed against all 30 journals and the script order.
- **Tests 2/3, 4 (the 4 daemons) and 8:** as stated.

**Gaps:**
1. **Missing SEGV tests.** onboard and a11y-profile-manager-indicator had none (C's requirement).
2. **"restart storms in 8/10"** should be 9/10: L6CB7 has an indicator-keyboard restart.
3. **Test-7 wording.** Only t001-failed was failed. t001-inactive was already inactive with NRestarts 0.
4. **Optional:**
   - the raw journal for test 5;
   - mention cinnamon-session's idle-monitor NoReply lines;
   - bamf's SEGV restart was "immediately on client request".

**Owner's actions:**
1. **SEGV/ABRT for onboard and a11y** (logs/11, second part). They are Python programs and survive a main-PID SEGV or
   keep children. With `kill-whom=all` SEGV both restarted once their last process ended. SIGABRT to all then gave
   code=dumped and a second restart (NRestarts 1 → 2).
2. **9/10** in README and PATCHES.
3. **Test-7 wording** corrected.
4. **Optional items:**
   - the journal of the test-5 window is saved (logs/13-fix-xloss-journal.txt);
   - the NoReply wording now includes cinnamon-session;
   - bamf's "immediately on client request" is noted in README.

## Round 2: INCOMPLETE (REVIEWED)

**Confirmed:**
- the 9/10 correction;
- the test-7 wording;
- the test-5 journal, which matches every number;
- a11y's SEGV and ABRT restarts.

**Open:**
- onboard's SEGV restart was not backed by the excerpt;
- the script for the second part was not committed.

**Owner's actions:**
- **onboard.** The raw journal is in logs/11b-autostart-crash-journal.txt: SEGV exit at 299.78 s, failed at 318.73 s,
  restart counter 1 at 319.86 s.
- **Script** fix/segv2.sh committed.
- **README** gives the 5 X-loss bamf range as 1.7-2.2 s.

## Round 3: INCOMPLETE (REVIEWED)

**Open items:**
- README credited onboard's SEGV exit to the kill-whom=all step. It came from the main-PID SEGV (step 1).
- A formatting glitch.
- fix/segv2.sh is not what ran: the logged lines carry the state and Result columns.

**Owner's actions:**
- The exact commands as run are saved in fix/segv2-as-run.txt, and segv2.sh is labelled a reconstruction.
- README now says the onboard exit came from step 1, followed by the cgroup ending and the restart.
- The a11y and ABRT bullets are separated.

## Round 4: PASS (REVIEWED)

- **segv2-as-run.txt** produces the exact line format of logs/11 part 2 and its journal excerpt. segv2.sh is labelled a
  reconstruction.
- **README test 4** matches logs/11 and 11b, with the onboard exit attributed to step 1.
- **Nothing from rounds 1-3 is open.**
- **Non-blocking:** the first [note] inside logs/11 credits both restarts to step 2; the round-2 note right after it
  corrects onboard.
