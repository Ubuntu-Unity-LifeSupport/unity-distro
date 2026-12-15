#!/bin/bash
# boot.sh N - UNITY-20261214-002, on builder: after a cold start of target2, wait for compiz to be 60 s old, run
# bootreport.sh B<N> (the boot's ibus starts), then logoutcycle.sh CB<N> (a user logout and the next session, as in
# UNITY-20261212-020's CB runs), into ../logs/05-boot-B<N>.txt, then power the guest off over ssh (the agent waits for
# poweroff and starts the VM again).
set -u
D=$(dirname "$(readlink -f "$0")")
L="$D/../logs/05-boot-B$1.txt"
until timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 'pgrep -u mike -x compiz' > /dev/null 2>&1; do sleep 5; done
ssh target2 'until [ "$(ps -o etimes= -p $(pgrep -u mike -x compiz | head -1) | tr -d " ")" -ge 60 ]; do sleep 5; done; bash ~/p1/bootreport.sh B'"$1"'; bash ~/p1/logoutcycle.sh CB'"$1" > "$L" 2>&1
cat "$L"
timeout 20 ssh target2 'sudo systemctl poweroff -i' > /dev/null 2>&1
