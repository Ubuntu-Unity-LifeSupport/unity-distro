#!/bin/bash
# prep-utest.sh - two unity source trees with unit tests enabled, for a test-only sbuild (UNITY-20261201-007):
#   u17:  the final +unity17 (64b04a1d)
#   base: 62adc60a (+unity16) plus only the tests commit 8395147b (the new tests must fail there)
set -eu
W=/srv/build/B-1201-007-utest
REPO=/home/claude/work/b/unity-distro-1201-007/packages/unity
mkdir -p "$W"
for v in u17 base; do
  D="$W/$v"
  [ -d "$D" ] && rm -rf -- "${D:?}"
  mkdir -p "$D/unity"
done
git -C "$REPO" archive 64b04a1d | tar -x -C "$W/u17/unity"
git -C "$REPO" archive 62adc60a | tar -x -C "$W/base/unity"
git -C "$REPO" diff 62adc60a 8395147b -- tests/test_gnome_session_manager.cpp | patch -d "$W/base/unity" -p1
for v in u17 base; do
  R="$W/$v/unity/debian/rules"
  sed -i 's/-DENABLE_UNIT_TESTS=OFF/-DENABLE_UNIT_TESTS=ON/' "$R"
  python3 - "$R" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
old = """override_dh_auto_test:
ifeq (,$(filter nocheck,$(DEB_BUILD_OPTIONS)))
\tmake -C obj-$(DEB_HOST_GNU_TYPE) check-headless
endif
"""
assert old in s, "test target not found"
s = s.replace(old, """override_dh_auto_test:
\tmake -C obj-$(DEB_HOST_GNU_TYPE)/tests test-gnome-session-manager
\tcd obj-$(DEB_HOST_GNU_TYPE)/tests && (dbus-run-session -- xvfb-run -a ./test-gnome-session-manager --gtest_filter='TestGnomeSessionManager.*' 2>&1 || true)
\techo "=== UNIT TEST RUN END ==="
""")
open(p, "w").write(s)
EOF
  grep -n "ENABLE_UNIT_TESTS\|test-gnome-session-manager" "$R"
done
echo "new test in base: $(grep -c OwnInhibitedRequestConfirmsOnlyWithoutInhibitors "$W/base/unity/tests/test_gnome_session_manager.cpp")"
echo "pending_kind_ in base: $(grep -c pending_kind_ "$W/base/unity/UnityCore/GnomeSessionManager.cpp"), in u17: $(grep -c pending_kind_ "$W/u17/unity/UnityCore/GnomeSessionManager.cpp")"
