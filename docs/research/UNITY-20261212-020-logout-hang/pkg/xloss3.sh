#!/bin/bash
# xloss3.sh TAG - UNITY-20261212-020 gate tests, on target2 with sudo: X loss under a fully started compiz, run on a fresh
# boot. Waits until the seat0 session's compiz is at least 60 s old, restarts lightdm, waits 100 s, then reports every
# unity7 and unity-panel-service line that matters (exits, restarts, Stopping/Stopped, stop timeouts, kills), all
# stop-sigterm timeouts, and the time from the restart to the new session's unity7.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
until [ -n "$cp" ] && [ "$(ps -o etimes= -p "$cp" | tr -d ' ')" -ge 60 ]; do sleep 5; cp=$(pgrep -u mike -x compiz | head -1); done
t0=$(cut -d' ' -f1 /proc/uptime)
echo "== xloss3 $1 $(date -u +%T)Z boot $(uptime -s): old compiz $cp age $(ps -o etimes= -p "$cp" | tr -d ' ') s, restart lightdm at uptime $t0"
systemctl restart lightdm
sleep 100
journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$t0" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a-2 && t <= a+100) print}}' > /var/log/t020/xloss3-$1.txt
J=/var/log/t020/xloss3-$1.txt
grep -E '(unity7|unity-panel-service)\.service: (Main process exited|Scheduled restart|State|Killing|Failed with)|(Stopping|Stopped|Started) (unity7|unity-panel-service)\.service' "$J" | sed 's/^/   /'
nu=$(grep 'Started unity7.service' "$J" | tail -1 | sed -E 's/^\[ *([0-9.]+)\].*/\1/')
echo "   unity7 Scheduled restart: $(grep -c 'unity7.service: Scheduled restart' "$J"); panel restarts: $(grep -c 'unity-panel-service.service: Scheduled restart' "$J"); stop-sigterm timeouts: $(grep -o -E '[^ ]+\.service: State .stop-sigterm. timed out' "$J" | sed 's/: State.*//' | tr '\n' ' ')"
echo "   new unity7 started $( [ -n "$nu" ] && echo "$nu - $t0" | bc || echo 'not within 100') s after the restart; now compiz $(pgrep -u mike -x compiz | head -1), unity7 $(systemctl --user -M mike@ show -p ActiveState --value unity7.service)"
