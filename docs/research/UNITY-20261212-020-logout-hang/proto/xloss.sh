#!/bin/bash
# xloss.sh N - UNITY-20261212-020 DC condition 1, on target2 with sudo: X loss under a fully started compiz. Waits until
# the seat0 session's compiz is at least 60 s old, restarts lightdm (the old X server goes away, autologin starts the
# next session), waits 70 s, then reports how the old unity7 ended (code=exited status=1 vs code=dumped), whether
# unity7 was auto-restarted, which units reached stop-sigterm timeouts, and when the new session's unity7 started.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
until [ -n "$cp" ] && [ "$(ps -o etimes= -p "$cp" | tr -d ' ')" -ge 60 ]; do sleep 5; cp=$(pgrep -u mike -x compiz | head -1); done
t0=$(cut -d' ' -f1 /proc/uptime)
echo "== xloss $1 $(date -u +%T)Z: old compiz $cp age $(ps -o etimes= -p "$cp" | tr -d ' ') s, restart lightdm at uptime $t0"
systemctl restart lightdm
sleep 70
journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$t0" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a && t <= a+70) print}}' > /var/log/t020/xloss-$1.txt
J=/var/log/t020/xloss-$1.txt
echo "   old unity7 end: $(grep -m1 'unity7.service: Main process exited' $J | sed 's/.*Main process exited, //')"
echo "   unity7 auto-restart scheduled: $(grep -c 'unity7.service: Scheduled restart' $J); XIO lines: $(grep -c 'XIO' $J)"
echo "   stop-sigterm timeouts: $(grep -o -E '[^ ]+\.service: State .stop-sigterm. timed out' $J | sed 's/: State.*//' | sort | uniq -c | tr '\n' ' ')"
echo "   new unity7 started: $(grep 'Started unity7.service' $J | tail -1 | awk '{print $2}' | tr -d ']'); now compiz $(pgrep -u mike -x compiz | head -1), unity7 $(systemctl --user -M mike@ show -p ActiveState --value unity7.service)"
