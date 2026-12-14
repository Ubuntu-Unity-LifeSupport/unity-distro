#!/bin/bash
# cold-first.sh N [PREFIX] - UNITY-20261212-020 (a): after a cold start of target2 (driven from the agent's session), the OLD1
# pattern: wait for the boot session's compiz, `systemctl restart lightdm`, then one cycle-a.sh logout (tag CB N,
# jobs-based scoring) of the session that restart started, then power the guest off over ssh.
set -u
D=$(dirname "$(readlink -f "$0")")
until timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 'pgrep -u mike -x compiz' > /dev/null 2>&1; do sleep 5; done
timeout 30 ssh target2 'echo "  '"${2:-CB}$1"' boot $(uptime -s), $(timedatectl show -p NTPSynchronized), restart lightdm at uptime $(cut -d" " -f1 /proc/uptime), boot-session compiz age $(ps -o etimes= -p $(pgrep -u mike -x compiz | head -1) | tr -d " ") s, unity7 $(systemctl --user -M mike@ show -p ActiveState -p NRestarts unity7.service 2>/dev/null | xargs)"; sudo systemctl restart lightdm'
X=${2:-CB}
bash "$D/cycle-a.sh" "$1" "$X"
timeout 60 ssh target2 "sudo sh -c 'journalctl -b --no-pager -o short-monotonic _UID=1000 > /var/log/t020/journal-boot-$X$1.txt'"
timeout 20 ssh target2 'sudo systemctl poweroff' > /dev/null 2>&1
