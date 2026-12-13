#!/bin/bash
# UNITY-20261212-013: install the built debs from ~/p013 on target and record what is installed
export LC_ALL=C
cd ~/p013 || exit 1
date -u; echo "== files"; sha256sum *
sudo DEBIAN_FRONTEND=noninteractive dpkg -i *.deb *.ddeb > /tmp/dpkg-i.log 2>&1; echo "dpkg -i rc=$?"
echo "== installed"; dpkg-query -W unity-control-center libunity-control-center1 unity-control-center-dbgsym libunity-control-center1-dbgsym
echo "== installed files"; sha256sum /usr/bin/unity-control-center /usr/lib/x86_64-linux-gnu/libunity-control-center.so.1.0.0 $(dpkg -L unity-control-center | grep "libsound.so$")
echo "== sudo apt-get check: $(sudo apt-get check >/dev/null 2>&1 && echo ok || echo FAIL)"; echo "== sudo dpkg --audit: $(sudo dpkg --audit | wc -l) lines"
echo "== panel processes running: $(pgrep -xc unity-control-c)"
