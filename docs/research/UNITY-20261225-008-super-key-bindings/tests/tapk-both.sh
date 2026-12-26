#!/bin/bash
# tapk-both.sh - builder (UNITY-20261225-008): the key-probe tap row on +unity28 (installed), then on the test build
# of +unity29, then the way back to +unity28 with stackcmp.
cd /home/claude/work/a/1225-008 || exit 1
chk() { echo "-- step $1 $(date -u +%T)"; test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
chk b28; bash tapk.sh b28 || exit 4
chk install; V=7.7.1+26.04.20260306-0ubuntu3+unity29
timeout 600 ssh target "cd ~/p8 && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb ./unity-uwidgets_${V}_all.deb 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100" || { echo "FAILED install"; exit 4; }
chk a29; bash tapk.sh a29; R=$?
chk back; W=7.7.1+26.04.20260306-0ubuntu3+unity28
timeout 600 ssh target "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove --allow-downgrades unity=$W unity-services=$W unity-schemas=$W libunity-core-6.0-9=$W unity-uwidgets=$W 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100"
(cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -2 | head -1)
echo "done $(date -u +%T) (a29 row rc $R)"
