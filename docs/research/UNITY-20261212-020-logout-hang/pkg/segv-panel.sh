#!/bin/bash
# segv-panel.sh TAG - UNITY-20261212-020 gate tests, on target2 as mike over ssh: kill -SEGV (an ordinary signal) to
# unity-panel-service in a live session and record whether systemd restarts it: its end, NRestarts, the new PID.
set -u
p=$(systemctl --user show -p MainPID --value unity-panel-service.service)
before=$(systemctl --user show -p NRestarts --value unity-panel-service.service)
since=$(date +%s)
echo "== segv-panel $1 $(date -u +%T)Z unity-panel-service $p (age $(ps -o etimes= -p "$p" | tr -d ' ') s), NRestarts before $before"
kill -SEGV "$p"
for i in $(seq 30); do
  sleep 1
  n=$(systemctl --user show -p MainPID --value unity-panel-service.service)
  [ "$n" != 0 ] && [ "$n" != "$p" ] && [ "$(systemctl --user show -p ActiveState --value unity-panel-service.service)" = active ] && break
done
echo "   after ${i} s: $(systemctl --user show -p MainPID -p ActiveState -p SubState -p NRestarts unity-panel-service.service | xargs)"
journalctl --user -q --no-pager --since "@$since" -u unity-panel-service.service | grep -E "Main process exited|Scheduled restart|Failed with|Started" | sed 's/^/   journal: /' | head -6
