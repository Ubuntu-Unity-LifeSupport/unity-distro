#!/bin/bash
# coldrun.sh N TAG [Q] [W] - UNITY-20261218-002 on builder, after a cold boot of target2: run stale.sh TAG Q W, fetch its
# dbus log and screenshots, write the timeline relative to Return (logs/N-TAG*.txt, shots/N-TAG-*.png), and print the
# result with the Search and Activate calls.
set -u
N=${1:?N}; TAG=${2:?tag}; Q=${3:-0.2}; W=${4:-2}
C=$(cd "$(dirname "$0")/.." && pwd); L=$C/logs
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes target2 true 2>/dev/null && break; sleep 3; done
ssh target2 "KILLLOADER=${KILLLOADER:-0} QUERY=${QUERY:-xterm} WARM=${WARM:-0} bash ~/p1/stale.sh $TAG $Q $W" 2>&1 | grep -v 'Unable to use GNOME' > $L/$N-$TAG.txt
scp -q target2:p1/$TAG-dbus.txt $L/$N-$TAG-dbus.txt
for s in home pre post; do scp -q target2:/var/tmp/.t1218/$TAG-$s.png $C/shots/$N-$TAG-$s.png 2>/dev/null; done
R=$(grep -o 'Return [0-9.]*' $L/$N-$TAG.txt | cut -d' ' -f2)
python3 $C/fix/dbustimeline.py $L/$N-$TAG-dbus.txt $R > $L/$N-$TAG-timeline.txt
cat $L/$N-$TAG.txt
grep -E 'CALL (Search|Activate)|RETURN (Search|Activate)' $L/$N-$TAG-timeline.txt | grep -E "\"${QUERY:-xterm}\"|Activate|RETURN Search" | head -12
