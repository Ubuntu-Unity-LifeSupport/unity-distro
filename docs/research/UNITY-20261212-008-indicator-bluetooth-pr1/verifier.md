# Verifier: indicator-bluetooth 0.0.6+17.10.20170605-0ubuntu7+unity2 (UNITY-20261212-008, 2026-12-12)

Verdict: **PASS** (REVIEWED, not INDEPENDENTLY_REPRODUCED). No blocking defect in the code, the source package, the
build or the target evidence. Independent subagent; summary of its report.

Checked by running:
- **Authorship:** `pull/1/head` fetched from GitHub into a scratch clone. e36f07b (tree 000c4aa) and 89585ed (tree
  2d55c49) are identical to the branch, on a373dcf = origin/unity/resolute. 0349094 changes only debian/changelog: the
  credit header and the split bullet with LP: #1557331, as DC condition 6 asked. The version is +unity2 and the trailer
  is UTC, with the same uploader identity as +unity1.
- **Source package:**
  - Format 1.0, non-native.
  - Ubuntu's 0ubuntu7 .dsc and orig were fetched from Launchpad: the orig sha256 is d67cf068...e846 in the card,
    Ubuntu's .dsc, our .dsc and on disk.
  - `dpkg-source -x` of our .dsc equals `git archive 0349094` (diff -r empty, executable bits included); as a control,
    Ubuntu's 0ubuntu7 unpacks identical to 3540ba2.
  - Our pool holds only the +unity1 .deb, so +unity2 is the first source upload; its file list equals +unity1's.
- **Build:** chroot 20261210T000000Z, successful. Every manifest hash matches the disk, as do the log, chroot and config
  hashes. lintian on Ubuntu's own 0ubuntu7 .dsc gives the same three source warnings; none is new.
- **Target evidence:**
  - Every count in the card's table matches the logs.
  - The tested deb (logs/05) is the built deb (886a998a...).
  - The mock's own counts add up to the bus counts.

Checked by reading:
- **The code:** the Design Challenger's findings hold in the source as built. update_device reads exactly the
  properties in is_menu_property. same_as covers everything rebuild_device_section shows. The root state depends only
  on connected, and update_connected also runs on removal. No new crash or leak path.

Minor documentation findings, fixed in the card and PATCHES after the review:
1. logs/08 is an earlier separate run, not the same run as logs/09.
2. The session manager's age is recorded only for the +unity2 boot (64 s).
3. PATCHES lacked:
   - the residuals UNITY-20261212-010/-011;
   - that testing was mock-only;
   - that the gigabyte growth did not reproduce;
   - the first-source-upload note.
4. +unity2 makes UNITY-20261212-011 more visible: scan-time rebuilds used to reset a stuck Connection switch.

Non-blocking notes:
- The changelog keeps "unity-panel-service grew by GiB" under the contributor's credit, though we did not reproduce it.
- logs/02 (first counts block), logs/03 and logs/04 come from the earlier bt.sh (32fb56d); the card now says so.
