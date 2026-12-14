#!/bin/bash
# segv.sh N - UNITY-20261212-020 prototype test on target2 (as mike over ssh): crash compiz with kill -SEGV in a
# live session (an ordinary signal, as in UNITY-20261202-001 G3) and record whether systemd restarts it and the
# desktop comes back: NRestarts, the new compiz PID and age, its exit lines and any status-1 or "Another" line.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
before=$(systemctl --user show -p NRestarts --value unity7.service)
since=$(date +%s)
echo "== segv $1 $(date -u +%T)Z compiz $cp (age $(ps -o etimes= -p $cp | tr -d ' ') s), NRestarts before $before"
kill -SEGV "$cp"
for i in $(seq 40); do
  sleep 1
  n=$(pgrep -u mike -x compiz | head -1)
  [ -n "$n" ] && [ "$n" != "$cp" ] && [ "$(systemctl --user show -p ActiveState --value unity7.service)" = active ] && break
done
sleep 8
n=$(pgrep -u mike -x compiz | head -1)
echo "   after ${i} s: compiz ${n:-none} (age $( [ -n "$n" ] && ps -o etimes= -p $n | tr -d ' ') s), unity7 $(systemctl --user show -p ActiveState -p SubState -p NRestarts unity7.service | xargs)"
journalctl --user -q --no-pager --since "@$since" -u unity7.service | grep -E "Main process exited|Scheduled restart|Failed with|Another|status=1|composite|already running" | sed 's/^/   journal: /' | head -8
