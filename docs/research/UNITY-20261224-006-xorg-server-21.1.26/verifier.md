# UNITY-20261224-006: verification

Result: PASS (REVIEWED, PATCH_CORRECT) (independent verifier, 2026-12-25, one
round, at meta commit 14eca19 and package commit cd659f3). No failure was
reproduced before and after, by design: nothing tries the overflows.

The verifier found the patch set to be upstream's, unchanged and complete,
and found statements in the records that were wrong or stronger than their
evidence. Those were corrected afterwards, and two rows were added; the
corrections and the added rows were not judged by the verifier.

Checked by the verifier with its own commands:

- Provenance: all 49 patch files name a commit of
  xorg-server-21.1.24..xorg-server-21.1.26 (60 commits, no merges);
  `git patch-id --stable` equal for 49 of 49, each file equal to
  `git format-patch -1` up to the signature; series order equals upstream
  order. The 11 commits not carried: three have the patch-id of a file
  already in debian/patches; one is the exact reverse of another (upstream's
  reason for the revert: it broke the driver ABI); two XQuartz, two CI, two
  release commits. The 10 commits after 21.1.26 on the branch hold no fix.
- Second source: gpgv good signatures on Debian's InRelease; the sha256
  chain to the orig tarball of 2:21.1.26-1; 1548 files in both the tarball
  and the tag, none differs.
- CVE ids: the 19 in the commit messages equal the changelog's 19. Since
  August, main and xwayland-24.1 name one more, CVE-2026-93522; at 21.1.26
  `glamor_upload_boxes()` has no such buffer and no 24-to-32-bit
  conversion: "does not apply" is right by reading.
- Changelog: 30 lines added, none removed; resolute, urgency high, UTC
  trailer; its text for users claims nothing beyond the evidence.
- Build: manifest bound to cd659f3; the five sha256 values equal in the test
  record, the manifest, build/ and on the test machine; 100 patches applied,
  offsets only, no fuzz; status successful. Confirmed: the gated build runs
  none of the unit tests. The test-only build: one aggregate line, PASS:
  tests, 2 SKIP, FAIL 0; that the EDID test ran follows from the patched
  test file being compiled into the program and `run_test(xfree86_test)`.
- The header: recompiled on amd64, `size_acts` 2 -> 4 and `num_syms`
  18 -> 20, all later members and both sizes unchanged. Spot checks of
  evdev, libinput, wacom and xorgxrdp: no access to the map members.
- The test machine: versions, the X log, /var/crash, apt's history against
  the record; first-start times, cycle times, pid lines, the way back and the
  smoke difference against their raw files.

Findings, and what was done:

1. The test record said xdotool and xrestop were removed; they were still
   installed. Corrected: the record now says they stay until the live check.
2. "Unity's Super key opens the Dash" was not shown: the row recorded only
   an active window id and that compiz ran, and the device it removed was
   the test's own. Corrected to what was measured, and replaced by three
   rows with real keys: Ctrl+Alt+L locks after a VT switch, after a suspend
   and resume, and after a second keyboard was plugged in and unplugged (the
   X log shows the removal).
3. The driver table missed modules that depend on xserver-xorg-core alone,
   TigerVNC's among them. The table was built a second time from the
   archive's Contents indexes (every package with files under
   usr/lib/xorg/modules): three more sources. TigerVNC's module does read
   the two structures, but only members whose offsets do not change. It was
   then installed from Ubuntu on the test machine with the new server:
   it loads, and keys typed by a VNC client arrive as the right keycodes in
   three layouts.
4. The unit tests are one aggregate result; the record says so now.
5. Smaller: "120 frames" was the script's setting, not a count; the wake
   time had no raw line; the xinput row left out that the device list
   changed its order. Reworded.
6. The "Not tested" list was incomplete: added a real monitor's EDID (in the
   test record), the unplugging of a physical device, GPU hotplug, indirect
   GLX, Xinerama, a 32-bit build, nvidia's modules.

Not checked by the verifier: exact.txt, tree-compare.txt and
non-security-commits.txt; whether upstream's fixes are right; nvidia's
modules; CVE-2023-5574's upstream status beyond the clone; a 32-bit layout;
the whole PATCHES.md row; the Dash on screen.
