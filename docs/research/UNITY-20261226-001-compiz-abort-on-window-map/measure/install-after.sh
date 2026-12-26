#!/bin/bash
# install-after.sh - builder (UNITY-20261226-001): the six compiz packages of the gated +unity4 build onto
# target (simulation first, --no-remove), hashes on both sides, smoke before and after, new login, stack comparison.
cd /home/claude/work/a/private-1226-001 || exit 1
test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present"; exit 3; }
O=/home/claude/work/a/unity-distro-1226-001/docs/research/UNITY-20261226-001-compiz-abort-on-window-map/build; V=0.9.14.2+25.10.20250930-0ubuntu3+unity4
F="compiz_${V}_all.deb compiz-core_${V}_amd64.deb compiz-gnome_${V}_amd64.deb compiz-plugins-default_${V}_amd64.deb libcompizconfig0_${V}_amd64.deb libdecoration0t64_${V}_amd64.deb"
echo "-- smoke before $(date -u +%T)"; (cd /home/claude/unity-distro && bash scripts/smoke.sh target > /home/claude/work/a/private-1226-001/rows/smoke-before.txt 2>&1; echo "smoke rc $?")
timeout 60 ssh target 'touch ~/.dirty; rm -rf -- ~/p9; mkdir ~/p9'; for f in $F; do timeout 120 scp -q $O/$f target:p9/ || exit 4; done
(cd $O && sha256sum $F) > rows/debs-sha256-builder.txt; timeout 60 ssh target "cd ~/p9 && sha256sum $F" > rows/debs-sha256-target.txt
echo "hashes equal on both sides: $(diff rows/debs-sha256-builder.txt rows/debs-sha256-target.txt > /dev/null && echo yes || echo NO)"
I=$(for f in $F; do printf './%s ' $f; done)
timeout 600 ssh target "cd ~/p9 && sudo apt-get install -s --no-remove $I 2>&1 | grep -i 'upgraded\|^Remv\|^Inst' ; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove $I 2>&1 | grep -i 'upgraded\|^E:'; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-110; echo \"compiz-core \$(dpkg-query -W -f '\${Version}' compiz-core); compiz pid \$(pidof compiz); deleted library maps: \$(sudo grep '(deleted)' /proc/\$(pidof compiz)/maps | grep -c '\\.so')\"" | tee rows/install-after.txt
(cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -3) | tee rows/stackcmp-after-install.txt
echo "-- smoke after $(date -u +%T)"; sleep 60; (cd /home/claude/unity-distro && bash scripts/smoke.sh target > /home/claude/work/a/private-1226-001/rows/smoke-after.txt 2>&1; echo "smoke rc $?"); diff rows/smoke-before.txt rows/smoke-after.txt | head -10; echo "done $(date -u +%T)"
