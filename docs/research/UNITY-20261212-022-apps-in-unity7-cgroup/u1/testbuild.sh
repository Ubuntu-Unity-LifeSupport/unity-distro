#!/bin/bash
# testbuild.sh TAG COMMIT - UNITY-20261212-022: a test-only sbuild of unity COMMIT under a local version
# <version of COMMIT>~TAG (from +unity19~t022u2, +unity21~t022u3), which sorts below that version and is never published. Built in
# /srv/build/B-1212-022/TAG with the live nux +unity3 build deps (as for UNITY-20261212-023); the debs are copied to
# the card's u1/TAG/ for installation on target2 with dpkg -i.
set -u
TAG=$1; COMMIT=$2
W=/srv/build/B-1212-022
REPO=/home/claude/work/b/unity-distro-1212-022/packages/unity
CARD=/home/claude/work/b/unity-distro-1212-022/docs/research/UNITY-20261212-022-apps-in-unity7-cgroup
DEPS=/home/claude/work/b/unity-distro-1212-023/docs/research/UNITY-20261212-023-compiz-panel-style-reentry/build-deps
CH=/home/claude/.cache/sbuild/chroots/resolute-amd64-20261210T000000Z.tar.zst
mkdir -p "$W"
[ -d "$W/$TAG" ] && rm -rf -- "${W:?}/${TAG:?}"
mkdir -p "$W/$TAG/unity"
git -C "$REPO" archive "$COMMIT" | tar -x -C "$W/$TAG/unity"
python3 - "$W/$TAG/unity/debian/changelog" "$TAG" "$COMMIT" <<'EOF'
import sys, email.utils, datetime
p, tag, commit = sys.argv[1:4]
s = open(p).read()
ver = s.split('(', 1)[1].split(')', 1)[0]
t = email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc)).replace('-0000', '+0000')
entry = (f"unity ({ver}~{tag}) UNRELEASED; urgency=medium\n\n"
         f"  * Test-only build of {commit} for UNITY-20261212-022. Not for publication.\n\n"
         f" -- Ubuntu Unity Life Support <mihail.rozshko@gmail.com>  {t}\n\n")
open(p, 'w').write(entry + s)
EOF
cd "$W/$TAG" || exit 1
dpkg-source -b unity > "$W/$TAG-source.out" 2>&1 || { echo "EXIT=src"; exit 1; }
EXTRA=()
for d in "$DEPS"/*.deb; do EXTRA+=(--extra-package="$d"); done
sbuild --chroot-mode=unshare --chroot="$CH" -d resolute --no-run-lintian --no-run-piuparts --no-run-autopkgtest \
  --build-dep-resolver=apt -A "${EXTRA[@]}" ./unity_*.dsc > "$W/$TAG-sbuild.out" 2>&1
rc=$?
echo "EXIT=$rc" >> "$W/$TAG-sbuild.out"
mkdir -p "$CARD/u1/$TAG"
cp "$W/$TAG"/*.deb "$CARD/u1/$TAG/" 2>/dev/null
tail -3 "$W/$TAG-sbuild.out"
