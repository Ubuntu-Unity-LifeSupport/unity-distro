#!/bin/bash
# boot.sh N - UNITY-20261212-022 race measurement, on builder: after a cold start of target2, wait for a session whose
# compiz is at least 60 s old, run launches.sh RN for the seven apps, fetch the trace into ../logs, print the first-fork
# summary, then power the guest off over ssh (the agent waits for poweroff and starts the VM again).
set -u
D=$(dirname "$(readlink -f "$0")")
until timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 'pgrep -u mike -x compiz' > /dev/null 2>&1; do sleep 5; done
ssh target2 'until [ "$(ps -o etimes= -p $(pgrep -u mike -x compiz | head -1) | tr -d " ")" -ge 60 ]; do sleep 5; done; echo "boot $(uptime -s) $(timedatectl show -p NTPSynchronized)"; bash ~/p1/launches.sh R'"$1"' writer firefox xterm mate-calc nemo rhythmbox vlc' > /dev/null 2>&1
C=$(ssh target2 'pgrep -u mike -x compiz | head -1')
ssh target2 "sudo cat /var/log/t022/forks-R$1.txt" > "$D/../logs/03-forks-R$1.txt"
ssh target2 "sudo cat /var/log/t022/launches-R$1.txt" > "$D/../logs/03-launches-R$1.txt"
echo "== R$1 compiz $C"
python3 "$D/firstfork.py" "$D/../logs/03-forks-R$1.txt" "$C"
timeout 20 ssh target2 'sudo systemctl poweroff -i' > /dev/null 2>&1
