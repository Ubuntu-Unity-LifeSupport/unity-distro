#!/bin/bash
# xloss2.sh N - UNITY-20261212-020 package test, on target2 with sudo: X loss under a fully started compiz (proto/xloss.sh
# with the journal window from t0-2 s, so the old unity7's end line is always in it). Waits until the seat0 session's
# compiz is at least 60 s old, restarts lightdm, waits 70 s, then reports every unity7 line that matters, unity7
# restarts, stop-sigterm timeouts, and when the new session's unity7 started.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
until [ -n "$cp" ] && [ "$(ps -o etimes= -p "$cp" | tr -d ' ')" -ge 60 ]; do sleep 5; cp=$(pgrep -u mike -x compiz | head -1); done
t0=$(cut -d' ' -f1 /proc/uptime)
echo "== xloss2 $1 $(date -u +%T)Z: old compiz $cp age $(ps -o etimes= -p "$cp" | tr -d ' ') s, restart lightdm at uptime $t0"
systemctl restart lightdm
sleep 70
journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$t0" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a-2 && t <= a+70) print}}' > /var/log/t020/xloss2-$1.txt
J=/var/log/t020/xloss2-$1.txt
grep -E 'unity7.service: (Main process exited|Failed with|Scheduled restart|Deactivated)|Stopped unity7|Started unity7' "$J" | sed 's/^/   /'
echo "   unity7 Scheduled restart: $(grep -c 'unity7.service: Scheduled restart' "$J"); dumped: $(grep -c 'unity7.service: Main process exited, code=dumped' "$J"); stop-sigterm timeouts: $(grep -c 'stop-sigterm. timed out' "$J")"
echo "   now compiz $(pgrep -u mike -x compiz | head -1), unity7 $(systemctl --user -M mike@ show -p ActiveState -p NRestarts unity7.service | xargs)"
