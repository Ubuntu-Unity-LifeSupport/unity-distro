#!/bin/bash
# stopload.sh N - UNITY-20261212-020 O2 check, on target2 with sudo: a normal stop of unity7 under load. Restarts
# lightdm once no session is on seat0 (so the restart kills nothing), waits until the new session's compiz is 10 s
# old (indicators and services still starting), sends Logout(1) through logout.sh, and after 25 s reports the
# "Stopping unity7"→"Stopped unity7" interval and any stop-sigterm timeout.
set -u
systemctl restart lightdm
cp=""
until [ -n "$cp" ] && [ "$(ps -o etimes= -p "$cp" | tr -d ' ')" -ge 10 ]; do sleep 1; cp=$(pgrep -u mike -x compiz | head -1); done
t0=$(cut -d' ' -f1 /proc/uptime)
bash /home/mike/p1/logout.sh SL$1 > /dev/null
sleep 25
J=$(journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$t0" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a-1 && t <= a+30) print}}')
s=$(echo "$J" | grep -m1 'Stopping unity7.service' | sed -E 's/^\[ *([0-9.]+)\].*/\1/')
e=$(echo "$J" | grep -m1 -E 'Stopped unity7.service|unity7.service: Deactivated' | sed -E 's/^\[ *([0-9.]+)\].*/\1/')
echo "== stopload $1: compiz age at Logout 10 s; unity7 Stopping $s, Stopped $e, interval $( [ -n "$s" ] && [ -n "$e" ] && echo "$e - $s" | bc) s; end: $(echo "$J" | grep -m1 'unity7.service: Main process exited' | sed 's/.*exited, //'); stop-sigterm timeouts: $(echo "$J" | grep -c 'stop-sigterm. timed out')"
