#!/bin/bash
# run-utest.sh TAG COMMIT TESTS [TESTFILE-FROM] - UNITY-20261212-023: a test-only sbuild of unity COMMIT with unit tests
# enabled, running the comma-separated test binaries TESTS. With TESTFILE-FROM, tests/test_gtk_setting.cpp and the
# tests/CMakeLists.txt line are taken from that commit (the control: the old code with the new test). Never published.
set -u
TAG=$1; COMMIT=$2; TESTS=$3; FROM=${4:-}
W=/srv/build/B-1212-023-utest
REPO=/home/claude/work/b/unity-distro-1212-023/packages/unity
CARD=/home/claude/work/b/unity-distro-1212-023/docs/research/UNITY-20261212-023-compiz-panel-style-reentry
CH=/home/claude/.cache/sbuild/chroots/resolute-amd64-20261210T000000Z.tar.zst
mkdir -p "$W"
[ -d "$W/$TAG" ] && rm -rf -- "${W:?}/${TAG:?}"
mkdir -p "$W/$TAG/unity"
git -C "$REPO" archive "$COMMIT" | tar -x -C "$W/$TAG/unity"
if [ -n "$FROM" ]; then
  git -C "$REPO" show "$FROM:tests/test_gtk_setting.cpp" > "$W/$TAG/unity/tests/test_gtk_setting.cpp"
  sed -i 's/^  add_unity_test (gtk-icon-info)$/  add_unity_test (gtk-icon-info)\n  add_unity_test (gtk-setting)/' "$W/$TAG/unity/tests/CMakeLists.txt"
fi
python3 "$CARD/unit-tests/utest-rules.py" "$W/$TAG/unity/debian/rules" "$TESTS" || exit 1
cd "$W/$TAG" || exit 1
dpkg-source -b unity > "$W/$TAG-source.out" 2>&1 || { echo "EXIT=src" > "$W/$TAG-sbuild.out"; exit 1; }
EXTRA=()
for d in "$CARD"/build-deps/*.deb; do EXTRA+=(--extra-package="$d"); done
sbuild --chroot-mode=unshare --chroot="$CH" -d resolute --no-run-lintian --no-run-piuparts --no-run-autopkgtest \
  --add-depends="xvfb, xauth, dbus-daemon" --build-dep-resolver=apt -A "${EXTRA[@]}" \
  ./unity_*.dsc > "$W/$TAG-sbuild.out" 2>&1
echo "EXIT=$?" >> "$W/$TAG-sbuild.out"
sed -n '/=== UNIT TEST RUN BEGIN ===/,/=== UNIT TEST RUN END ===/p' "$(ls -t "$W/$TAG"/*.build | head -1)" | grep -v -E '^\[ *[0-9]+%\]' > "$CARD/unit-tests/$TAG.txt"
