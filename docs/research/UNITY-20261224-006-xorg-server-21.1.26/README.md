# UNITY-20261224-006: xorg-server, the fixes of upstream's 21.1.25 and 21.1.26

Package: xorg-server 2:21.1.22-1ubuntu1.3+unity3 (on the published +unity2).

## Defect

Our xserver-xorg-core was Ubuntu's 2:21.1.22-1ubuntu1.3 with the upstream
commits of 21.1.23 and 21.1.24. Upstream released X.Org Server 21.1.25
(2026-10-07) and 21.1.26 (2026-11-10) with fixes for 19 CVEs that ours did
not have. Stock Ubuntu 26.04 does not have them either (its tracker says
"needed" or "needs-triage"). Found by UNITY-20261222-005.

What a user was exposed to: memory errors in the handling of requests (XKB,
XInput, GLX, RandR, pointer barriers, Xv, XTest, XRes, present). A program
that is already connected to the X server, one in the user's session or one
let in over a forwarded display, could crash the server, which ends the
session, or by the advisories possibly run code in it; the server runs as
root on our systems. One error is triggered by the data a monitor sends
(EDID). On our setup the server is started with `-nolisten tcp`, so nothing
here is reachable from the network.

## Existing fix

Upstream's, released. The CVE ids and their commits, from the commit
messages:

- 21.1.25: CVE-2026-88812 (c724006ee), 93515 (a469f98bc), 93516
  (9442a53c1), 93517 (3961cdca4), 93518 (558ba8f78), 93519 (9c3880d07, with
  4a1a50b53 and 8ffcbd09c from 21.1.26), 93520 (5ec0535af), 93521
  (00ce692c7), 93523 (aa56160fa), 93524 (927ee1282), 93536 (4c9c345d2);
- 21.1.26: CVE-2026-109091 (d88f0f7fd and its test 56e4ab6e8), 109092
  (a4d7800f0), 109093 (99ce069ae), 109094 (a59678e49), 109095 (99e647e91),
  109096 (1376ac1f0), 109903 (a11d070e4), 109904 (a3899d75e).

Fixed in the same releases without a CVE id: a double free in
RegionValidate (d3d92167d); a division by zero, a read past an array and an
endless loop with a keymap that has no groups (0cfe06578, c1f87673a,
e43063a23, be8da1869); an event structure of which only 4 bytes were
cleared before use (74314086f).

Not included, and why:

- CVE-2026-93522: no commit on the 21.1 branch. Its fix (ad26c26bf on
  upstream's main, d6deb27b6 on xwayland-24.1) resizes a conversion buffer
  in `glamor_upload_boxes()` that the 21.1 branch does not have. Debian's
  tracker marks xorg-server "not affected"; Ubuntu's says "needed". By
  reading the 21.1.26 code (owner and Design Challenger), not by a test.
- CVE-2023-5574 (low; Xvfb in a multi-screen setup): no upstream fix on
  this branch; open in Ubuntu and Debian too.

Carrying 21.1.26 as a version instead was measured in September
(research/xorg-versioning): any version above Ubuntu's 21.1.22-1ubuntuN
blocks Ubuntu's own later uploads. So the commits are carried on Ubuntu's
version, as before.

## Change

`debian/patches/upstream-21.1.26/`: 49 of the 60 commits between the tags
xorg-server-21.1.24 and xorg-server-21.1.26, as `git format-patch` wrote
them, in upstream order. Not carried: the two release commits, two XQuartz
and two CI commits, 8d604fa14 (already carried), 431125a21 and 640a96717
(Ubuntu's 1ubuntu1.3 has them), and 0fb16f3da with its own revert
a10192e7c.

Why all and not only the 22 commits that name a CVE: the range holds the
fixes without a CVE id named above, and the result is the state upstream
released, which others run. (The 22 would apply alone; that was tried.) The
27 commits without a CVE id were each read: review/non-security-commits.txt.
Five change only meson files and are inert here, since this package builds
with autotools.

That what we carry is upstream's, shown three ways (review/):

- patch-table.txt: for 49 of 49 patch files, `git patch-id` and the
  added and removed lines equal those of the commit named in the file;
- exact.txt: on upstream's tag xorg-server-21.1.22, our 81 carried
  upstream patches (31 + 1 + 49) apply; adding the 14 commits of the range
  that are not carried gives exactly the tree of the tag xorg-server-21.1.26;
- second-source.txt: the clone was checked against a second source.
  Debian unstable's `xorg-server_21.1.26.orig.tar.gz`, reached through
  Debian's signed chain (InRelease signature good, Sources.xz and the
  tarball with the listed sha256): all 1548 files that exist in both the
  tarball and the tag are identical.

On our tree the whole series of 100 patches applies with no failed hunk and
no fuzz.

### One commit changes an installed header

558ba8f78 (CVE-2026-93518) widens four counters in `include/xkbstr.h` from
unsigned short to unsigned int. On amd64 no member after them moves and the
sizes stay (XkbServerMapRec 64 bytes, XkbClientMapRec 48): the old padding
takes the widening (both layouts compiled by the Design Challenger). Only a
module built against the old header that reads `size_acts` or `num_syms`
itself would read wrong. review/driver-table.txt: of the 29 sources in
resolute whose binaries depend on the server's input or video ABI, the 23
with source were fetched and searched; none reads these structures in a
server module. The 6 nvidia sources are proprietary and could not be read.
The module ABI numbers are unchanged upstream.

That table goes by what packages depend on. Going by what they install
(the archive's Contents indexes: 28 packages with files under
usr/lib/xorg/modules) adds three sources. Two do not use the structures.
The third does: TigerVNC's Xorg module (`libvnc.so` in
tigervnc-xorg-extension) reads `map->modmap`, `map->key_sym_map`,
`map->syms`, `server->acts` and `server->key_acts`. It reads none of the
four widened counters, and every member it does read keeps its offset
(review/layout-amd64.txt: only `size_acts` and `num_syms` move). And it
was tried: Ubuntu's tigervnc-xorg-extension loads in the new server, and
keys typed by a VNC client arrive as the right keycodes in three layouts,
with the keymap replaced in between (gate/target-test.txt).

### One behaviour change

9442a53c1 (CVE-2026-93516) frees the passive grabs that name a device when
the device is removed. The shell's hotkeys are passive grabs. Tested with
real keys: Ctrl+Alt+L still locks the session after a second keyboard was
plugged in and unplugged, after a VT switch and back, and after a suspend
and resume (which removes no device in this machine).

## Build

build/, from package commit cd659f3. The chroot is a new snapshot,
20261225T000000Z: the tarball of 20261218 used for the packages of last
week was older than seven days and is refused by the build script. So this
build's environment is the archive of 25 December.

The package's own build does not run the server's unit tests: Ubuntu's
`debian/rules` calls `dh_auto_test` outside the build directory, so only an
Xvfb start with `xdpyinfo` runs. The design had said otherwise. A second,
test-only build of the same source on the same chroot ran `make check` in
the build tree afterwards (raw/testbuild-sbuild.log), once: the test
program `tests` passed (one aggregate result; by test/tests.c it holds,
among others, the xkb, xfree86 with the new EDID test, input, touch, XTest
and XInput 2 protocol tests); the two piglit scripts were skipped (piglit
is not installed); nothing failed. Stock Ubuntu's build of this package
runs none of them either.

## Tests

gate/target-test.txt. Tested in a virtual machine only (VirtualBox, the
modesetting driver on vmwgfx, glamor). Not tested, because it cannot be
here: any real hardware at all; real GPU drivers (intel, amdgpu, nouveau,
nvidia) and GPU hotplug; more than one screen; a real monitor's EDID; the
unplugging of a physical input device; touch and gesture devices; clients
of the other byte order; a 32-bit build; nvidia's modules, built against
the old headers; Xwayland.

No crafted request was sent to the server. That the fixes fix is taken from
upstream: the patches are upstream's unchanged, and upstream's tests pass.

## For users

- The fix takes effect when the X server is started again: log out and in,
  or reboot. A session started before the update keeps the old server.
- The way back, tried on the test machine: `apt-get install
  --allow-downgrades xserver-xorg-core=2:21.1.22-1ubuntu1.3+unity2
  xserver-common=2:21.1.22-1ubuntu1.3+unity2
  xserver-xorg-legacy=2:21.1.22-1ubuntu1.3+unity2` and a reboot.
- When Ubuntu uploads its next xorg-server for 26.04 (1ubuntu1.4), apt will
  prefer it to ours. If that upload does not carry these fixes they are gone
  on that machine until we rebase. Our watch (research/xorg-versioning)
  reports such an upload when it appears in any pocket, and the rebase is
  done then.
- Xwayland is not built from this package and not installed by our desktop.
  Ubuntu's xwayland has the same open notices; that is Ubuntu's package.

## What we watch from now on

The existing watch sees Ubuntu's uploads, not upstream's releases, which is
how 21.1.25 and 21.1.26 went unnoticed for weeks. `scripts/
security_base_check.py --debian` (docs/TESTING.md) shows when Debian
unstable has a newer upstream version than our base; it is run before each
release round and weekly. A timer that reports by itself is planned.

## Publication

- Source: commits 05b842c (the 49 patches and the series lines) and cd659f3
  (changelog) on Ubuntu-Unity-LifeSupport/xorg-server branch
  a/UNITY-20261224-006, on the published +unity2 2ac6784. This time the
  source package is in the repository too (the .dsc with Ubuntu's orig
  tarball and our .diff.gz); for +unity1 and +unity2 only binaries were.
- Build: build/ (chroot snapshot 20261225T000000Z).
- Repository: database backup
  `~/backups/UNITY-20261224-006-20261225T101619Z` (list sha256
  1f7e45b390e06ce50ff52f88ee747ff763d75feee22e6e64f3c9dbd449567fa8),
  snapshot `unity-resolute-20261224-006`. Against the live
  `unity-resolute-20261222-014` it adds xorg-server +unity3: the source,
  eight binary packages (xserver-xorg-core, xserver-common,
  xserver-xorg-legacy, xserver-xorg-dev, xvfb, xnest, xserver-xephyr,
  xorg-server-source) and five debug packages; it removes nothing
  (gate/snapshot-diff.txt). The files in the pool have the sha256 values of
  the manifest (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json): newer than resolute's
  2:21.1.22-1ubuntu1 and resolute-updates' 2:21.1.22-1ubuntu1.3, and apt's
  candidate for every binary.
- Published 2026-12-25T10:54:36Z; live check gate/target-verification.txt.
  The first release run was held: the build's five debug symbol packages
  (xserver-xorg-core-dbgsym and four more) were new package names for our
  repository, which need an approval at the signer's console. While that
  was awaited, a second build without debug packages was prepared as a
  fallback (version +unity4: one line in debian/rules and a changelog
  entry; its code and data sections identical to +unity3's; retested and
  verified). The approval came, +unity3 was published with its debug
  packages, and the fallback was not used and is not in the repository or
  in the package's public branch.
- For the next xorg-server version: it brings debug packages again, under
  the same names, which are then no longer new.
