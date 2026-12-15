#!/bin/bash
# boot.sh N - UNITY-20261212-022 U1 survival run, on builder: after a cold start of target2, wait for a session whose
# compiz is at least 60 s old, run survive.sh S<N>, save its output to ../logs/08-survive-S<N>.txt and the process list
# beside it, then power the guest off over ssh (the agent waits for poweroff and starts the VM again).
set -u
D=$(dirname "$(readlink -f "$0")")
L="$D/../logs/08-survive-S$1.txt"
until timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 'pgrep -u mike -x compiz' > /dev/null 2>&1; do sleep 5; done
ssh target2 'until [ "$(ps -o etimes= -p $(pgrep -u mike -x compiz | head -1) | tr -d " ")" -ge 60 ]; do sleep 5; done; echo "boot $(uptime -s) $(timedatectl show -p NTPSynchronized)"; bash ~/p1/t022u2/survive.sh S'"$1" > "$L" 2>&1
ssh target2 "cat /var/tmp/survive-S$1.list" > "$D/../logs/08-survive-S$1.list" 2>/dev/null
grep -E '^--|GONE|running|unity7 Active' "$L" | grep -v 'gone:'
timeout 20 ssh target2 'sudo systemctl poweroff -i' > /dev/null 2>&1
