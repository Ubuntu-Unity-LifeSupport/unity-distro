# Verifier, UNITY-20261214-002, unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu7+unity19

**Who.** An ephemeral general-purpose subagent following `.claude/agents/adversarial-verifier.md`. It was read-only and
had no VM access.

## Round 1: INCOMPLETE (REVIEWED), source c01df29, build build-usd

**Confirmed:**
- **The diff** removes only the AUTO_START watch/unwatch and its comment (DC condition 2). The remaining fcitx watch does
  not auto-start. The changelog date is in UTC, and +unity19 is the next version after the published +unity18.
- **The build manifest** hashes match the files and the debs installed on target2. All 7 test suites report 0 failures,
  and `check-local` ran test-keyboard-ibus-utils.
- **The cycles:** 12/12 with 0 activations against a baseline of 6/12, with the same wait on both sides.
- **The other checks:**
  - mode none against +unity18;
  - reconnect with 0 CRITICAL;
  - 3/3 logouts clean;
  - U5CB9: no lingering `--daemonize` daemon in 5+4 rounds;
  - the indicator-keyboard timeout appears in logs/16 only.

**Missing or inaccurate:**
1. **fcitx mode was never run.** `im-config -n fcitx` was refused, so mode none ran twice. The README, PATCHES and the
   evidence all claimed fcitx.
2. **Doubled engine fetches were not measured.**
3. **README, U5CB9 row:** "old session gone, no ibus-daemon left" is not true for logs/16 or logs/20 round 1 at the 26 s
   check.
4. **README, cold boots row:** "B2: 1 start" is wrong. logs/25 reads the whole boot, so it shows 4 starts.
5. **The lightdm "changed on disk" warning** in logs/12 is unexplained.
6. **PATCHES** did not mention the UNITY-20261215-006 residual.
7. Small point: "make check 2/2" counts the first suite only.

**Owner's actions:**
1. **fcitx5.** fcitx5 5.1.19 was installed from the archive, since im-config 0.62 has no fcitx 4 mode. Modes none, fcitx5
   and ibus were re-run on +unity19 and +unity18 (logs/22, logs/23); the first runs were kept as `…-fcitx-not-run`.
   - +unity19: 0 ibus starts in none and fcitx5. fcitx5 itself started in fcitx5 mode.
   - +unity18: one panel-less activation in each mode.
2. **Engine fetches.** Counted with uprobes, with the build's dbgsym installed (i1/fetch.bt, i1/fetchcount.sh, logs/26):
   one `clear_ibus`, one `fetch_ibus_engines` and one result per restart, in two rounds.
3. **README rows** for U5CB9, cold boots and the build were corrected.
4. **lightdm warning.** It was investigated: no system reload and no package change in the window. The cause was not
   found, and it is recorded as harmless.
5. **PATCHES row** updated: fcitx5, the fetch count, UNITY-20261215-006.

## Round 2: PASS (REVIEWED), source c01df29

**Confirmed:** all round-1 items are closed; all 7 DC conditions are met by the logs:
- **fcitx5 runs:** logs/22 and 23.
- **Fetch count:** logs/26 shows 1/1/1 per round, with no growth.
- **Corrected README rows:** U5CB9 3/2, B1/B2, and the build's 7 suites.
- **PATCHES:** it now names UNITY-20261215-005 and -006, fcitx5, and the fetch count.

**Text fixes asked for, and made:**
- **U5CB9 row.** "Still closing" became "still `state=active`", with the source of each 100 s result.
- **Evidence.** `sbuild_runs` now says 7 suites, and `regression_test` uses the same wording.
- **lightdm-warning checks** are logged in logs/27.

**For C or the DC:** DC condition 5 said "modes none and fcitx5 behave the same as before". They do not:
- +unity18 activated a panel-less ibus in both modes, because the user manager keeps `GTK_IM_MODULE=ibus`;
- +unity19 does not.
The change is disclosed in README and PATCHES, and it needs explicit acceptance.

## Round 3: PASS (REVIEWED), source 09b428f, build build-usd2

The changelog sentence (DC round 2 item 2) and the rebuild were checked.
- **Changelog.** c01df29..09b428f changes only debian/changelog, and the trailer is UTC.
- **build-usd2.** Its manifest matches the artifacts and the tree of 09b428f.
- **Debs.** The Verifier unpacked both builds itself. They differ only in changelog.Debian.gz (with md5sums) and in the
  tIME chunk of 7 PNGs.
- **README code argument** (lines 1333 and 2423 at 09b428f): correct. Small note: the call also needs at least one input
  source configured, which changes nothing.
- **PATCHES and evidence** point to 09b428f and build-usd2.
