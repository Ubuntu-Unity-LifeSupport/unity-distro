#!/bin/bash
# taprow.sh - builder (UNITY-20261225-008): the plain Super tap on +unity28 (installed now) and on the test build of
# +unity29, 30 taps at each of two lengths without a tracer, then 12 taps at 0.08 s under count.bt; way back to +unity28.
cd /home/claude/work/a/1225-008 || exit 1
chk() { test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
one() { # one PREFIX
  chk "$1"; scp -q tap.py target:p4/
  ssh target "cd ~/p4; export DISPLAY=:0; python3 tap.py $1-tap 30" > rows/$1-tap.txt 2>&1; head -1 rows/$1-tap.txt; bash tapcount.sh $1-tap
  bash run.sh $1-taptr tap.py $1-taptr 12 0.08; head -1 rows/$1-taptr.txt; bash tapcount.sh $1-taptr
}
echo "builder load $(cut -d' ' -f1 /proc/loadavg) $(date -u +%T)"; one b28
chk install; V=7.7.1+26.04.20260306-0ubuntu3+unity29
ssh target "cd ~/p8 && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb ./unity-uwidgets_${V}_all.deb 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100"
echo "builder load $(cut -d' ' -f1 /proc/loadavg) $(date -u +%T)"; one a29
chk back; W=7.7.1+26.04.20260306-0ubuntu3+unity28
ssh target "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove --allow-downgrades unity=$W unity-services=$W unity-schemas=$W libunity-core-6.0-9=$W unity-uwidgets=$W 2>&1 | tail -1; bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-100"
(cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -2 | head -1); echo "done $(date -u +%T)"
