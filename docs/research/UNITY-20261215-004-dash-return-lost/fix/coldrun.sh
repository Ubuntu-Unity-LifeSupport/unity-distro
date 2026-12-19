#!/bin/bash
# coldrun.sh N TAG Q - UNITY-20261215-004 on builder, after a cold boot of target2: run dashtest.sh TAG with READY=1
# (Unity has finished starting) and Return Q s after typing, fetch its dbus log, write the timeline relative to Return
# (logs/N-TAG*.txt), and print the result with Unity's Search("xterm") call/reply and any Activate call.
set -u
N=${1:?N}; TAG=${2:?tag}; Q=${3:?Q}
C=$(cd "$(dirname "$0")/.." && pwd); L=$C/logs
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes target2 true 2>/dev/null && break; sleep 3; done
ssh target2 "READY=1 MON=${MON:-0} bash ~/p1/dashtest.sh $TAG 20 $Q" > $L/$N-$TAG.txt 2>&1
scp -q target2:p1/$TAG-dbus.txt $L/$N-$TAG-dbus.txt
R=$(grep -o 'Return [0-9.]*' $L/$N-$TAG.txt | cut -d' ' -f2)
python3 $C/fix/dbustimeline.py $L/$N-$TAG-dbus.txt $R > $L/$N-$TAG-timeline.txt
sed -n '1,3p' $L/$N-$TAG.txt
U=$(grep -m1 -oE 'CALL Search (:1\.[0-9]+)->com.canonical.Unity.Scope.Home serial=[0-9]+ string "[^"]*" \| string "xterm"' $L/$N-$TAG-timeline.txt | grep -oE ':1\.[0-9]+' | head -1)
grep -E "CALL Search $U->com.canonical.Unity.Scope.Home .*\"xterm\"|RETURN Search .* to $U |CALL Activate $U" $L/$N-$TAG-timeline.txt | head -6
