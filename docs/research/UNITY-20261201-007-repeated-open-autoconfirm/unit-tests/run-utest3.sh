#!/bin/bash
# run-utest3.sh - three trees (f4a51334, the new head, 62adc60a); like run-utest.sh, but the 20261210 chroot and packages from archive.ubuntu.com instead of
# snapshot.ubuntu.com (outage 2026-12-02..10). Test-only builds: never published, so no snapshot pin is needed.
set -u
W=/srv/build/B-1201-007-utest
CH=/home/claude/.cache/sbuild/chroots/resolute-amd64-20261210T000000Z.tar.zst
DEPS=/home/claude/work/b/unity-distro-1201-007/docs/research/UNITY-20261201-007-repeated-open-autoconfirm/build-unity17-deps
EXTRA=()
for d in "$DEPS"/*.deb; do EXTRA+=(--extra-package="$d"); done
for v in f4a u17 base; do
  cd "$W/$v" || exit 1
  rm -f -- *.dsc *.tar.xz
  dpkg-source -b unity > "$W/$v-source.out" 2>&1 || { echo "EXIT=src" > "$W/$v-sbuild.out"; continue; }
  sbuild --chroot-mode=unshare --chroot="$CH" -d resolute --no-run-lintian --no-run-piuparts --no-run-autopkgtest \
    --chroot-setup-commands="grep -rl snapshot.ubuntu.com /etc/apt | xargs sed -i -E 's#https://snapshot.ubuntu.com/ubuntu/[0-9TZ]+#http://archive.ubuntu.com/ubuntu#'" \
    --add-depends="xvfb, xauth, dbus-daemon" --build-dep-resolver=apt -A "${EXTRA[@]}" \
    ./unity_*.dsc > "$W/$v-sbuild.out" 2>&1
  echo "EXIT=$?" >> "$W/$v-sbuild.out"
done
echo ALLDONE > "$W/done"
