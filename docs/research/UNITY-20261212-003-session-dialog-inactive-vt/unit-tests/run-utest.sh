#!/bin/bash
# run-utest.sh - UNITY-20261212-003: a test-only sbuild of unity cc3e71e9 (+unity18) with unit tests enabled, running
# the session test binaries (session-controller, session-view, gnome-session-manager). Never published.
set -u
W=/srv/build/B-1212-003-utest
REPO=/home/claude/work/b/unity-distro-1212-003/packages/unity
CARD=/home/claude/work/b/unity-distro-1212-003/docs/research/UNITY-20261212-003-session-dialog-inactive-vt
CH=/home/claude/.cache/sbuild/chroots/resolute-amd64-20261210T000000Z.tar.zst
mkdir -p "$W"
[ -d "$W/u18" ] && rm -rf -- "${W:?}/u18"
mkdir -p "$W/u18/unity"
git -C "$REPO" archive cc3e71e9 | tar -x -C "$W/u18/unity"
R="$W/u18/unity/debian/rules"
python3 "$CARD/unit-tests/utest-rules.py" "$R" || exit 1
python3 "$CARD/unit-tests/utest-fixture.py" "$W/u18/unity/tests/test_gnome_session_manager.cpp" || exit 1
EXTRA=()
for d in "$CARD"/build-deps/*.deb; do EXTRA+=(--extra-package="$d"); done
cd "$W/u18" || exit 1
dpkg-source -b unity > "$W/u18-source.out" 2>&1 || { echo "EXIT=src" > "$W/u18-sbuild.out"; exit 1; }
sbuild --chroot-mode=unshare --chroot="$CH" -d resolute --no-run-lintian --no-run-piuparts --no-run-autopkgtest \
  --add-depends="xvfb, xauth, dbus-daemon" --build-dep-resolver=apt -A "${EXTRA[@]}" \
  ./unity_*.dsc > "$W/u18-sbuild.out" 2>&1
echo "EXIT=$?" >> "$W/u18-sbuild.out"
