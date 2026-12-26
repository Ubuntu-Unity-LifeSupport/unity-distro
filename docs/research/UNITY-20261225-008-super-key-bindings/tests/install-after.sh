#!/bin/bash
# install-after.sh - builder (UNITY-20261225-008): on a quiet builder repeat the before cells with CapsLock and NumLock
# on +unity28; then put the test build of +unity29 on target (five installed unity packages; simulate first and show
# the Remove line; --no-remove), new login, and run all rows; stack and smoke around it.
cd /home/claude/work/a/1225-008 || exit 1
chk() { test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
V=7.7.1+26.04.20260306-0ubuntu3+unity29; O=/srv/build/A-1225-008/out1
chk before-quiet; echo "== before, quiet builder (load $(cut -d' ' -f1 /proc/loadavg)): caps and num on +unity28"
for L in caps num; do ssh target "python3 ~/p4/lockmod.py $L on"
  bash run.sh beforeq-$L row1.py beforeq-$L 4 && python3 read1.py rows/beforeq-$L.txt rows/beforeq-$L.trace > rows/beforeq-$L-read.txt; ssh target "python3 ~/p4/lockmod.py $L off"; grep "^A/\|^N4/\|^per Super" rows/beforeq-$L-read.txt; done
chk install; echo "== stack and smoke before"; (cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -2 | head -1; bash scripts/smoke.sh target > /home/claude/work/a/1225-008/rows/smoke-before.txt 2>&1; echo "smoke rc $?")
ssh target 'touch ~/.dirty; mkdir -p ~/p8'
scp -q $O/unity_${V}_amd64.deb $O/unity-services_${V}_amd64.deb $O/unity-schemas_${V}_all.deb $O/libunity-core-6.0-9_${V}_amd64.deb $O/unity-uwidgets_${V}_all.deb target:p8/
ssh target "cd ~/p8 && sha256sum *unity29*.deb" > rows/debs-sha256-target.txt; (cd $O && sha256sum unity_${V}_amd64.deb unity-services_${V}_amd64.deb unity-schemas_${V}_all.deb libunity-core-6.0-9_${V}_amd64.deb unity-uwidgets_${V}_all.deb) > rows/debs-sha256-builder.txt
echo "hashes equal on both sides: $(diff <(sort rows/debs-sha256-target.txt) <(sort rows/debs-sha256-builder.txt) >/dev/null && echo yes || echo NO)"
ssh target "cd ~/p8 && sudo apt-get install -s --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb ./unity-uwidgets_${V}_all.deb 2>&1 | LC_ALL=C grep -v '^Inst\|^Conf' | tail -3"
chk apt
ssh target "cd ~/p8 && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb ./unity-uwidgets_${V}_all.deb 2>&1 | tail -1; dpkg-query -W -f '\${Package} \${Version}\n' unity unity-services unity-schemas libunity-core-6.0-9 unity-uwidgets"
ssh target 'bash ~/p4/relogin.sh 2>&1 | tail -1'
echo "== stack after install"; (cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -8)
bash after.sh after
echo "== smoke after"; (cd /home/claude/unity-distro && bash scripts/smoke.sh target > /home/claude/work/a/1225-008/rows/smoke-after.txt 2>&1; echo "smoke rc $?"); diff rows/smoke-before.txt rows/smoke-after.txt && echo "smoke equal"
