#!/bin/bash
# lboot.sh SET N (LOAD=1 passes the load option) - UNITY-20261212-022, on builder: after a cold start of target2, run launchtest.sh SET-N as soon as
# ssh answers, save to ../logs/22-launch-SET-N.txt, fetch any failure screenshot, then power the guest off.
set -u
D=$(dirname "$(readlink -f "$0")")
L="$D/../logs/22-launch-$1-$2.txt"
until timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 true > /dev/null 2>&1; do sleep 3; done
ssh target2 "LOAD=${LOAD:-0} QUICK=${QUICK:-0} AGE=${AGE:-20} bash ~/p1/launchtest.sh $1-$2" > "$L" 2>&1
mkdir -p "$D/../logs/shots"; scp -q "target2:/var/tmp/t022s/$1-$2-*.png" "$D/../logs/shots/" 2>/dev/null
grep -E '^==|^   (writer|firefox|xterm)|failures' "$L"
timeout 20 ssh target2 'sudo systemctl poweroff -i' > /dev/null 2>&1
