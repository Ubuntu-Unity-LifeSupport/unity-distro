#!/bin/bash
# batch2.sh - builder (UNITY-20261225-008), after the Verifier's round 1: the Shift and keypad variants on +unity28
# (installed now) and on the test build of +unity29; on +unity29 also the 33 lens rows of UNITY-20261225-004 and one
# lock by idleness; way back to +unity28. The uinput keyboard helper gets keypad key names first (restart of keyd.py).
cd /home/claude/work/a/1225-008 || exit 1
chk() { echo "-- step $1 $(date -u +%T)"; test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
chk keyd
echo "== helper check $(date -u +%T)"; timeout 30 ssh target 'cd ~/p4; grep -c "kp4=75" keyd.py; ps -eo pid,args | grep "[k]eyd.py 1000" | cut -c1-60; export DISPLAY=:0; timeout 10 python3 kb.py key esc; echo "helper answer rc=$?"' || { echo "FAILED helper check $(date -u +%T)"; exit 4; }
timeout 120 scp -q variants.py /home/claude/work/a/1225-004/lens2.py /home/claude/work/a/1225-004/idle.sh target:p4/
tapq() { chk "$1"; echo "== plain tap, $1, builder load $(cut -d' ' -f1 /proc/loadavg) $(date -u +%T); unit-chroot processes of B: $(ps -eo args | grep -c "[m]ake\|[c]c1plus")"; timeout 120 scp -q tap.py target:p4/; timeout 900 ssh target "cd ~/p4; export DISPLAY=:0; python3 tap.py $1-tap 30" > rows/$1-tap.txt 2>&1; head -1 rows/$1-tap.txt | cut -c1-150; bash tapcount.sh $1-tap; }
var() { chk "$1"; bash run.sh $1-variants variants.py $1-variants 3 && python3 keys.py rows/$1-variants.txt rows/$1-variants.trace 13 84 14 > rows/$1-variants-read.txt; cut -c1-250 rows/$1-variants-read.txt; tail -1 rows/$1-variants.txt | cut -c1-200
  timeout 60 ssh target 'for p in $(pidof soffice.bin); do kill $p; done; sleep 2; export DISPLAY=:0; python3 ~/p4/kb.py wins | grep -v "unity-\|Hud\|Xdnd"'; }
echo "== before (+unity28), load $(cut -d' ' -f1 /proc/loadavg) $(date -u +%T)"; var b28
chk install; V=7.7.1+26.04.20260306-0ubuntu3+unity29
timeout 600 ssh target "cd ~/p8 && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb ./unity-uwidgets_${V}_all.deb 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100"
echo "== 33 lens rows on +unity29 $(date -u +%T)"; chk lens
timeout 600 ssh target 'cd ~/p4; export DISPLAY=:0; python3 lens2.py h1' > rows/lens2-h1-after-unity29.txt 2>&1; tail -2 rows/lens2-h1-after-unity29.txt | cut -c1-160
mkdir -p pics/h1 && timeout 120 scp -q "target:p4/h1-*.png" pics/h1/ && (cd pics/h1 && bash /home/claude/work/a/1225-004/read.sh h1) > rows/lens2-h1-after-unity29-read.txt
echo "rows read: $(wc -l < rows/lens2-h1-after-unity29-read.txt); differing from the after read of +unity28 (g2): $(diff <(sed 's/^g2-//' /home/claude/work/a/1225-004/runs/lens2-g2-after-unity28-read.txt) <(sed 's/^h1-//' rows/lens2-h1-after-unity29-read.txt) | grep -c '^[<>]')"
echo "== after (+unity29) variants $(date -u +%T)"; var a29
echo "== idle lock on +unity29 $(date -u +%T)"; chk idle
timeout 400 ssh target 'export DISPLAY=:0; python3 ~/p4/kb.py key esc; for p in $(pidof unity-control-center); do kill $p; done; sleep 1; bash ~/p4/idle.sh i2' > rows/idle-lock-i2-unity29.txt 2>&1; cat rows/idle-lock-i2-unity29.txt | cut -c1-170
tapq a29q
chk back; W=7.7.1+26.04.20260306-0ubuntu3+unity28
timeout 600 ssh target "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove --allow-downgrades unity=$W unity-services=$W unity-schemas=$W libunity-core-6.0-9=$W unity-uwidgets=$W 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100"
(cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -2 | head -1)
tapq b28q
echo "done $(date -u +%T)"
