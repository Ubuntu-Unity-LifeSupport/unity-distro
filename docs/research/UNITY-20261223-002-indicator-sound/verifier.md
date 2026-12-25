# Verifier: UNITY-20261223-002

Round 1: INCOMPLETE (records). Round 2: PASS. Review status REVIEWED: the verifier operated no VM; all rows from the test machine are the implementer's.

## Round 2

PASS

Review status: REVIEWED (not INDEPENDENTLY_REPRODUCED; I operated no VM and sent no command
to target; the target rows are the owner's). Task UNITY-20261223-002, indicator-sound
12.10.2+18.10.20180612-0ubuntu7+unity2, source e1e957d (unchanged since round 1), verifier
round 2, 2026-12-25. A PASS is a verification result, not permission to publish.

## Round 1 findings against the corrected card

1. Target rows not run by the verifier - ACCEPTED by the coordinator; stays as the limit of
   this review (REVIEWED). Not run by me in either round: mute through the indicator's own
   action, a second identical step, the indicator's journal on +unity2.

2. Smoke "after" not from +unity2 - ANSWERED. `raw/smoke-after2.txt` is gone (not in raw/,
   not named in the card). `raw/smoke-after-unity2.txt` line 1: `2026-12-25T14:05:49Z
   installed: indicator-sound ...+unity2; indicator pid 37618 running 99 s; session (compiz)
   age 94 s; update-notifier age 35 s; X-GNOME-Autostart-Delay=60`; last line `# smoke rc 0`.
   `diff raw/smoke-before.txt <(sed '1d;$d' raw/smoke-after-unity2.txt)`: no output, equal.
   update-notifier started 59 s into the session, which fits the delay of 60 and gives the
   sentence about `smoke-after.txt` (card 148-150) its raw line. "about 40 s after a login"
   for smoke-after.txt itself still has no line; it is hedged and nothing rests on it.

3. Logout rows without a version - ANSWERED for +unity2, ADMITTED for +unity1.
   `raw/rows-after-versioned.txt` lines 1, 3, 7, 9 print +unity2; rows took 0.30, 0.07,
   0.44 s. With `raw/rows-after.txt` (0.21, 0.18, 0.13, 0.23, 0.08) the range is 0.07 to
   0.44 s: card line 154 is right. "Thirteen logout rows on +unity1 ... 0.09 to 0.55 s"
   (card 128-130): rows-series1.txt 10 rows + rows-onscreen.txt 3 rows, min 0.09 (b5), max
   0.55 (p1): right. The card now says these files print no version and "were taken before
   the first build existed": the owner's copies are from 12:05:10 and 12:36:36 UTC, the
   changelog commit is 12:37:32 and the first build's result file 12:54:19, so that holds.

4. Sentences without a raw line - ANSWERED:
   - volume keys: now "was not examined here" (card 38-39).
   - OOM: `raw/slow-stop-and-assert.txt` line 5 (`unity-session.service: The kernel OOM
     killer killed some processes in this unit`), line 32 the stop of indicator-sound in the
     same session end; the file is byte-identical to the owner's copy written 11:46 UTC.
   - earlier assertion: same file line 49; "ordinary use" removed, "what was done in that
     session is not known" added.
   - key entry: "by the code" (card 138).
   - notify-send picture: the command is given and "the command's output on the bus was not
     kept" is said (card 58-62).
   - owner's agreement: "recorded by the coordinator; there is no file for it here".
   - "fixed in the places read", with what was not searched (card 11-17).

5. Difference from the overlay - ANSWERED (card 23-26: same place, same idea, different
   code; both differences described correctly against `found/overlay/*.patch`).

6. indicator-sound-dbgsym is a new name - with the coordinator; not a matter of this review.

7. Small points of round 1 (the 95 s interval in assert-before-d2, two Notify calls per step,
   no "locked" line in icon-after-i4) - not taken up; none changes a claim.

## Did the corrections break anything

- Staged: 40 files, all additions, under the card's directory, plus `M docs/PATCHES.md`
  (three rows, "built, not published"). The package tree is at e1e957d. The card's
  buildinfo still has the hash of out2's.
- New numbers checked: 0.07-0.44 s (above), thirteen (above), smoke equality (above).
- One thing I could not derive, in the "not taken" part only: `raw/stoptimes-target.txt`
  line 4 gives the slow stop as 9.74 s at epoch 1797958656.586 (16:57:36.586 UTC = 18:57:36
  local), while `raw/slow-stop-and-assert.txt` line 32 shows "Stopping indicator-sound" at
  18:57:29.650, which is 6.94 s earlier, not 9.74. The lines of that file are not in time
  order (lines 2-6), so the printed times may not be the ones stoptimes.py used. The card's
  claims (none over 20 s; the OOM killer in that session end) do not depend on the
  difference. Worth one sentence or a look by the owner; not a blocker.
- `raw/slow-stop-and-assert.txt` prints times without dates (boot ids only); that the
  assertion line is from before the task rests on `stoptimes-target.txt` line 18 (count 1,
  written 11:46 UTC, before the first test row).

## Missing proof

None that blocks. The fixes rest on the owner's target rows (no test runs in the build, as
the card says); independent reproduction was not done and is not claimed.

## Rows I ran

Builder only, read-only: `git diff --cached --stat`, the card, the three new raw files, the
diff of the smoke files, `cmp` of slow-stop-and-assert.txt with the owner's copy, sha256sum
of the buildinfo, `date -u -d @1797958656`. `~/coordinator/PAUSE` absent at start and end. No
hook refused a command.

## End state

target: not touched and not read by me in either round. Note for the owner: by
`raw/smoke-after-unity2.txt` line 1 the machine was on +unity2 at 14:05:49Z; whether it was
taken back to +unity1 afterwards is not in the card. builder: this file and
verifier-round1.md are the only files I wrote.

## Round 1

INCOMPLETE

Review status: REVIEWED (not INDEPENDENTLY_REPRODUCED). Task UNITY-20261223-002,
indicator-sound 12.10.2+18.10.20180612-0ubuntu7+unity2, source e1e957d, verifier round 1,
2026-12-25.

No finding says a fix does not work. The code, the built binary and the supplied before/after
rows agree for all three changes. The verdict is INCOMPLETE for two reasons: the independent
rows on target were not run (finding 1), and the card's smoke check "after the upgrade" is not
shown to be from +unity2 (finding 2). Findings 3-5 are sentences with no raw line behind them.

## Findings

1. **Independent rows on target: NOT RUN, by rule. No command was sent to target.**
   The brief asked me to install the .deb on `target` and run rows. The role file I was told
   to follow says "Never operate A/B test VMs" and "You do not ... operate either VM"
   (`.claude/agents/adversarial-verifier.md`); `docs/ENGINEERING-PROCESS.md` section 5 says
   "The implementer alone operates its assigned VM and supplies the runtime evidence. The
   verifier does not ... operate a VM"; the `bugfix-verification` skill says the same. A
   brief from another agent does not lift a project rule, so I did not ssh to target at all
   (not even read-only). Consequence: nothing below is independently reproduced; the mute
   action, the second identical step and the indicator's journal on +unity2 were not looked
   at by me. If May or C wants the verifier to run rows on the owner's VM, that needs their
   word (or a change of the role file), not the owner's.
   Also by the role file the verifier writes no file; I wrote this one file because the brief
   names it as the place of the verdict, and nothing else.

2. **Smoke "after the upgrade" is not shown to be +unity2 (TEST_INVALID / missing proof).**
   Card lines 135-137: "Smoke check before and after the upgrade: equal (smoke-before.txt,
   smoke-after2.txt)". `raw/smoke-after2.txt` carries no package version and no time (the
   file has only bus names, autostart units, processes, failed units). The owner's copies in
   `/home/claude/work/a/1223-002/runs/` have these mtimes (UTC): rows-after.txt 13:50:04,
   smoke-after.txt 13:51:12, back-forward.txt 13:52:22, smoke-after2.txt 13:52:35.
   `raw/back-forward.txt` line 13 ends "back to the published version (left so): installed
   ...+unity1". So smoke-after2 was copied 13 s after the run that left the machine on
   +unity1; by the order of the files it compares +unity1 with +unity1. (Inference from
   mtimes of the copies, not a measurement on target.) The one smoke that probably is from
   +unity2, `raw/smoke-after.txt`, differs from smoke-before by one line
   (`/usr/bin/update-notifier`, diff line 74); the card's explanation "taken 40 s after a
   login ... update-notifier starts 60 s after login" has no raw line.
   Missing proof: one smoke.sh run on +unity2, later than 60 s after login, with the
   installed version of indicator-sound and the time in the same file, equal to smoke-before.

3. **Logout rows carry no version.** Card lines 118-120 ("Thirteen logout rows on +unity1 ...
   0.09 to 0.55 s") and 138-139 ("Five logout rows on +unity2 ... 0.08 to 0.23 s"). The
   numbers match: `raw/rows-series1.txt` p1-p5 0.55/0.37/0.48/0.45/0.35, b1-b5
   0.11/0.13/0.23/0.12/0.09; `raw/rows-onscreen.txt` 0.28/0.22/0.11; `raw/rows-after.txt`
   0.21/0.18/0.13/0.23/0.08. But none of the three files names the installed version or the
   indicator's pid/binary; "+unity1" and "+unity2" rest on the order of the work only.
   (This concerns the "not taken" point, not a fix.)

4. **Sentences with no raw line in the card:**
   - line 34-35 "The volume keys were not affected; their bubble comes from the settings
     daemon" - nothing in raw/.
   - lines 117-118 "one of 9.7 s in a session end where the kernel's OOM killer was at work" -
     `raw/stoptimes-target.txt` line 4 has the 9.74 s only; the OOM line is in
     `/home/claude/work/a/1223-002/runs/slow-stop-and-assert.txt` line 5, which is not in the
     card.
   - lines 94-95 "once from ordinary use before this task" - `raw/stoptimes-target.txt` line
     18 gives the count 1 (file written 11:46 UTC, before the first test row at 12:07, so it
     is not the tests' own line); "ordinary use" is not shown.
   - lines 126-128 "leaves the entry in the key until the next player is added or removed" -
     `raw/removed-player.txt` shows the entry staying over three restarts; "until ..." is
     code reading. "one warning at each start": the file has 4 warnings for 3 restarts
     (lines 6-9), the first at the key change.
   - lines 54-55 `raw/bubble-notify-send-app-icon.png`: no line says what was sent (the
     picture has a value bar, so it was not "an application icon only").
   - lines 21-22 "the project's owner agreed to take it on 2026-12-25" - no record cited
     (may be right to keep out of a public card; I could not check it).
   - line 11 "None of the five is fixed elsewhere": the discovery report
     (`found/REPORT.md` line 15, 66) says Ayatana's per-file history, issues, pull requests
     and Lomiri were not reached. The card admits the issue tracker only. Ayatana at 083efc9
     does have the unpatched code in all five places (checked: info-notification.vala:87-88,
     media-player-mpris.vala:266, sound-menu.vala:422, main.c:109-112, service.vala:578-582),
     and the 0ubuntu7->0ubuntu10 diff (`found/lp/u7-u10.diff.gz`, 65 lines, read whole)
     touches CMakeLists.txt, changelog and main.c only.

5. **"The other two differ from the overlay's text" (card line 22) is true but narrow.**
   `found/overlay/fix-notification-icon.patch`: an extern declaration plus
   `notify_notification_set_app_icon(n, icon);` on the same line position as our
   `n.set ("app-icon", icon);` (between `update` and `clear_hints`).
   `remove-playlist-item-only-if-present.patch`: `if (player_section.get_n_items () == 3)`
   where ours has `> PlayerSectionPosition.PLAYLIST`; same two lines, same place. So: same
   place and same idea, different expression. The playlists line is identical to the
   overlay's, as the card says (even the blob id d2bef66). The changelog's "the changes were
   written against the upstream source" covers that identical line as well.

6. **New binary name for the release (process note, not about the fix).**
   The build has `indicator-sound-dbgsym` (.changes line 35). The live pool has other
   packages' ddebs (174 files) but `/srv/aptly/public/pool/main/i/indicator-sound/` holds only
   `indicator-sound_...+unity1_amd64.deb`. If dbgsym is published, it is a name not yet live
   and the signer holds it for May; tell C before the gate.

7. Small: the test rows on +unity1 and +unity2 for the assertion differ in one interval
   (`raw/assert-before-d2.txt` lines 6 and 10: 95 s between "VLC stopped" and "indicator
   restarted"; `raw/assert-after.txt` e21-e23: 5 s). The menu dumps are the same, so I do not
   think it matters; it is not mentioned. `raw/icon-after-i4.txt` has no "locked no" line
   (the before file has one; the after picture shows bubbles, so the session was unlocked).
   Each step gives 2 Notify calls before and after; the card does not say so.

## What was checked and holds

- **Diff 338d8fd..e1e957d**: 4 files, +22 -2; three one-purpose source commits and the
  changelog commit. `git diff --numstat` for debian/changelog: `18 0` (additions only).
  Trailer `Fri, 25 Dec 2026 12:34:41 +0000`, commit time 12:37:32 +0000: UTC.
- **Code**: `PlayerSectionPosition` is LABEL=0, PLAYER_CONTROLS=1, PLAYLIST=2
  (sound-menu.vala:33-37), so `get_n_items () > PLAYLIST` is "has a third item"; the branch
  needs `play_control_index != -1`, so index 1 exists. libnotify 0.8.8
  (`libnotify/notification.c`): `update` sets the image-path hint (664-681), `clear_hints`
  empties the table (1759-1767), `show` sends `priv->app_icon` or the global one and falls
  back to icon_name only below spec 1.1 (1264-1269); notify-osd answers spec "1.1"
  (stack.c:904) and takes image_data, image_path, image-path, then the icon parameter
  (stack.c:749-774); its capabilities have no "actions" (stack.c:872-880). The property
  "app-icon" exists in 0.8.8 (notification.c:230). `CALL_MODE` gives icon "" as before.
- **Build**: manifest `source_commit` e1e957d3c34125a212c32e57fc58b9b5f1e18fc2, task_id
  UNITY-20261223-002, result PASS. sha256 of the .deb
  8c364726220aad650e9c2125b2956228e315f42e43b0efa6a2c4c65d60e7075c = manifest = .changes.
  The card's build/ copies (log, manifest, dsc, buildinfo) have the same hashes as out2.
- **Binary, +unity1 (pool) against +unity2 (out2)**: same file list, same Depends; only
  `indicator-sound-service` and `changelog.Debian.gz` differ. In the service binary:
  string `app-icon` absent in +unity1, present in +unity2; calls to `g_object_set` 0 -> 1;
  calls to `g_menu_model_get_n_items` 5 -> 6, the new one followed by `cmp $0x2,%eax` before
  `g_menu_remove` (0x2c6be-0x2c6d4, function located with the ddeb's symbols); in
  `got_playlists_proxy` the object given to the signal connection is the proxy just stored
  in `priv->playlists_proxy` (0x32c2e-0x32c83).
- **Tests in the build**: none ran. sbuild log lines 3565-3569: `override_dh_auto_test` ->
  `ARGS=-V dh_auto_test` -> nothing. CMakeLists.txt:78-81 has `enable_testing()` and
  `add_subdirectory(tests)` commented; they are active in 0ubuntu3 (385a5c4) and commented in
  0ubuntu7 (56cb8b8, changelog "Disable tests as gtest no longer supports C++11"). The card
  says this correctly (lines 24-26). So the fixes rest on the target rows alone.
- **Card tables against raw**: icon table = `raw/icon-before-i3.txt` lines 3-14 and
  `raw/icon-after-i4.txt` lines 2-13 (values 16/56/96/0; libnotify4 0.8.8-1; deleted
  mappings 0; versions named in line 2 / line 1). Pictures: four thin lines before, icon and
  bar after, bar lengths fit 16/56/96/0. Playlists table = `raw/playlists-before-l2.txt` and
  `raw/playlists-after-l3.txt` lines 2-21, every cell. Assertion: 1798201568.524896 -
  1798201568.241605 = 0.28 s (`raw/assert-before-d2.txt` lines 31-32); three runs without a
  line and with the same dumps (`raw/assert-after.txt` e21-e23); the other order gave no
  line before (`assert-before-d1.txt`) or after (e1), same dumps. Stop times: 370, median
  0.29, max 9.74, over 20 s: 0 (`raw/stoptimes-target.txt` lines 1-2). Activatable: 0
  (`raw/activatable.txt` line 10). Back and forward: "", audio-volume-high, ""
  (`raw/back-forward.txt` lines 6, 9, 13). Rhythmbox: submenu with four lists
  (`raw/players-m1.txt` lines 10-15).

## Rows I ran

On target: none (finding 1). On builder, read-only: git diff/log/numstat in the package
tree; sha256sum of out2 and of the card's build/; dpkg-deb -x of both .debs and the .ddeb into
my scratchpad; strings, readelf -n, nm on the debug file, objdump -d; grep of the sbuild log,
of libnotify, notify-osd and Ayatana sources; zcat of found/lp/u7-u10.diff.gz. Key outputs:

    debian/changelog numstat:      18  0
    file lists u1/u2:              SAME_FILELIST
    strings -x app-icon:           u1: none   u2: 1 line
    get_n_items / g_object_set / cmp $0x2 after get_n_items:   u1 5 0 0    u2 6 1 1
    build ids:                     u1 b68be522...  u2 52097d17... (= the ddeb's)
    diff smoke-before smoke-after2: equal; smoke-before vs smoke-after: 74d73 < /usr/bin/update-notifier
    ~/coordinator/PAUSE:           absent at start and at end

No hook refused a command. No aptly, sbuild, git commit/push, pkill or pgrep was run.

## End state

- target: not touched by me. I did not check it; by `raw/back-forward.txt` line 13 the owner
  left it on +unity1. The gsettings key and ~/p1223 were not read by me.
- builder: one file written, this one. Unpacked copies of the two .debs and the .ddeb are in
  the session scratchpad only.
