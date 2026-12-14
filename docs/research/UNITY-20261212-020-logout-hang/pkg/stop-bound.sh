#!/bin/bash
# stop-bound.sh - UNITY-20261212-020 gate tests, on target2 as mike over ssh: show the 15 s stop bound of
# unity-panel-service. A process stopped with SIGSTOP cannot act on SIGTERM, like a panel blocked in a synchronous
# D-Bus call; `systemctl --user stop` must then SIGKILL it at TimeoutStopSec. Starts the panel again afterwards.
set -u
p=$(systemctl --user show -p MainPID --value unity-panel-service.service)
echo "== stop-bound $(date -u +%T)Z unity-panel-service $p, TimeoutStopUSec=$(systemctl --user show -p TimeoutStopUSec --value unity-panel-service.service)"
kill -STOP "$p"
s=$(date +%s.%N)
systemctl --user stop unity-panel-service.service
e=$(date +%s.%N)
echo "   systemctl stop returned after $(echo "$e - $s" | bc) s; state $(systemctl --user show -p ActiveState -p Result unity-panel-service.service | xargs)"
journalctl --user -q --no-pager --since "@${s%.*}" -u unity-panel-service.service -o short-monotonic | grep -E "Stopping|State|Killing|Main process exited|Stopped|Scheduled restart" | sed 's/^/   journal: /'
systemctl --user start unity-panel-service.service
echo "   started again: $(systemctl --user show -p MainPID -p ActiveState unity-panel-service.service | xargs)"
