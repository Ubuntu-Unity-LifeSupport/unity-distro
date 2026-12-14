#!/bin/bash
# stopload2.sh N - UNITY-20261212-020 package test, on target2 with sudo: a normal stop of unity7 under load
# (proto/stopload.sh with the window from t0-2 s and every unity7 end line recorded). Restarts lightdm once no
# session is on seat0, waits until the new session's compiz is 10 s old, sends Logout(1) through logout.sh, and after
# 25 s prints the target-stopped line, all unity7 end lines, the interval and any stop-sigterm timeout.
set -u
systemctl restart lightdm
cp=""
until [ -n "$cp" ] && [ "$(ps -o etimes= -p "$cp" | tr -d ' ')" -ge 10 ]; do sleep 1; cp=$(pgrep -u mike -x compiz | head -1); done
t0=$(cut -d' ' -f1 /proc/uptime)
bash /home/mike/p1/logout.sh SL2-$1 > /dev/null
sleep 25
journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$t0" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a-2 && t <= a+30) print}}' > /var/log/t020/stopload2-$1.txt
J=/var/log/t020/stopload2-$1.txt
echo "== stopload2 $1 $(date -u +%T)Z: compiz $cp age at Logout 10 s, Logout at uptime $t0"
grep -E 'Stopped target unity-session.target|unity7.service: (Main process exited|Failed with|Deactivated|Consumed)|Stopped unity7|stop-sigterm' "$J" | sed 's/^/   /'
s=$(grep -m1 'Stopped target unity-session.target' "$J" | sed -E 's/^\[ *([0-9.]+)\].*/\1/')
e=$(grep -m1 -E 'Stopped unity7.service|unity7.service: Deactivated' "$J" | sed -E 's/^\[ *([0-9.]+)\].*/\1/')
echo "   interval target-stopped -> unity7 stopped: $( [ -n "$s" ] && [ -n "$e" ] && echo "$e - $s" | bc || echo 'n/a') s; stop-sigterm timeouts: $(grep -c 'stop-sigterm. timed out' "$J")"
