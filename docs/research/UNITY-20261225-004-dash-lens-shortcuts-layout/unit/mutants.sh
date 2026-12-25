#!/bin/sh
# mutants.sh - UNITY-20261225-004, inside the unit-test chroot: does TestShortcutForKeycode fail when the helper is
# broken? Three one-line changes to /src/plugins/unityshell/src/UnityshellPrivate.cpp, one at a time; each is built,
# the test run, and the file put back. Expected: the fix passes, every mutant fails.
cd /src; F=plugins/unityshell/src/UnityshellPrivate.cpp; cp $F /tmp/orig.cpp
run() { (cd /src/obj && make -j1 test-unityshell-private > /make-$1.log 2>&1) || { echo "$1: BUILD FAILED"; return; }
  out=$(sh /runtest.sh --gtest_filter='TestUnityshellPrivate.TestShortcutForKeycode' 2>&1)
  echo "$1: $(echo "$out" | grep -E '^\[  (PASSED|FAILED)  \]' | head -1 | tr -s ' '); failed expectations: $(echo "$out" | grep -c 'Failure$')"; }
run fix
sed -i '/^char ShortcutForKeycode/,/^}/{/if (!keycode)/,/return 0;/d}' $F; grep -c "if (!keycode)" $F; run m1-keycode-0-allowed; cp /tmp/orig.cpp $F
sed -i 's/static_cast<unsigned char>(shortcut) < 0x80 \&\& keycode_of(shortcut) == keycode/keycode_of(shortcut) == keycode/' $F; run m2-non-ascii-looked-up; cp /tmp/orig.cpp $F
sed -i 's/keycode_of(shortcut) == keycode)/keycode_of(shortcut) != keycode)/' $F; run m3-wrong-comparison; cp /tmp/orig.cpp $F
run fix-again
cmp -s /tmp/orig.cpp $F && echo "source restored"
