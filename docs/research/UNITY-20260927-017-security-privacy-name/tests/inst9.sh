#!/bin/bash
# inst9.sh - target: unity-control-center +unity9 and its library from the built files, in a running session; the installed program and catalogue against the .deb
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive; V=15.04.0+23.04.20230220-0ubuntu13+unity9
date -u +%FT%TZ; dpkg-query -W unity-control-center libunity-control-center1
S apt-get install -y -q --no-remove ./unity-control-center_${V}_amd64.deb ./libunity-control-center1_${V}_amd64.deb 2>&1 | grep "upgraded,\|^Setting\|^E:"
dpkg-query -W unity-control-center libunity-control-center1; sha256sum *unity-control-center*+unity9_amd64.deb; echo "dpkg -V: $(S dpkg -V unity-control-center libunity-control-center1)"
for f in usr/bin/unity-control-center usr/share/locale/ru/LC_MESSAGES/unity-control-center.mo usr/share/locale/uk/LC_MESSAGES/unity-control-center.mo; do echo "$f installed $(sha256sum < /$f | cut -c1-16) in the .deb $(dpkg-deb --fsys-tarfile unity-control-center_${V}_amd64.deb | tar -xO ./$f | sha256sum | cut -c1-16)"; done
