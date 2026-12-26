#!/bin/bash
# owed3.sh - builder (UNITY-20261225-008): owed3.py under count.bt on +unity28 (installed) and on the +unity29 test
# build; way back with stackcmp. Every remote step has a time limit.
cd /home/claude/work/a/1225-008 || exit 1
chk() { echo "-- step $1 $(date -u +%T)"; test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
row() { chk $1; bash run.sh $1-owed3 owed3.py $1-owed3 || { echo "FAILED $1"; return 1; }; python3 keys.py rows/$1-owed3.txt rows/$1-owed3.trace 38 10 17 18 > rows/$1-owed3-read.txt; grep -v "^cycle" rows/$1-owed3.txt | cut -c1-230; awk -F'|' '{print $1 "|" $(NF-1) "|" $NF}' rows/$1-owed3-read.txt | cut -c1-200; mkdir -p pics/$1-owed3; timeout 120 scp -q "target:p4/$1-owed3-*.png" pics/$1-owed3/; }
timeout 60 ssh target 'export DISPLAY=:0; python3 ~/p4/kb.py wins | grep -v "unity-\|Hud\|Xdnd"; pidof unity-control-center || (setsid unity-control-center >/dev/null 2>&1 & sleep 4)'
row b28
chk install; V=7.7.1+26.04.20260306-0ubuntu3+unity29
timeout 600 ssh target "cd ~/p8 && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb ./unity-uwidgets_${V}_all.deb 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100" || { echo "FAILED install"; exit 4; }
timeout 60 ssh target 'export DISPLAY=:0; pidof unity-control-center || (setsid unity-control-center >/dev/null 2>&1 & sleep 4); python3 ~/p4/kb.py wins | grep -v "unity-\|Hud\|Xdnd"'
row a29
echo "-- stays on +unity29 for a look at the windows $(date -u +%T)"; echo "done $(date -u +%T)"
