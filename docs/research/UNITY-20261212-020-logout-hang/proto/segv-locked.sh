#!/bin/bash
# segv-locked.sh N - UNITY-20261212-020 DC condition 9, locked part, on target2 as root: lock the seat0 session of
# mike with light-locker, record the lock state, crash compiz with kill -SEGV, and record the unit's end, the restart,
# any "already has a window manager" or status=1 line, and the lock state again. Unlock is done afterwards from the
# VM console and recorded separately.
set -u
U="systemctl --user -M mike@"
S=$(loginctl list-sessions --no-legend | awk '$2==1000 && $4=="seat0" {print $1}' | head -1)
lockstate() { echo "LockedHint=$(loginctl show-session "$S" -p LockedHint --value) VT=$(fgconsole)"; }
cp=$(pgrep -u mike -x compiz | head -1)
before=$($U show -p NRestarts --value unity7.service)
echo "== segv-locked $1 $(date -u +%T)Z session $S compiz $cp (age $(ps -o etimes= -p "$cp" | tr -d ' ') s), NRestarts before $before"
systemd-run -q -M mike@ --user light-locker-command -l
for w in $(seq 20); do sleep 1; [ "$(fgconsole)" = 8 ] && [ "$(loginctl show-session "$S" -p LockedHint --value)" = yes ] && break; done; sleep 2
echo "   before kill: $(lockstate)"
since=$(date +%s)
kill -SEGV "$cp"
for i in $(seq 40); do
  sleep 1
  n=$(pgrep -u mike -x compiz | head -1)
  [ -n "$n" ] && [ "$n" != "$cp" ] && [ "$($U show -p ActiveState --value unity7.service)" = active ] && break
done
sleep 8
n=$(pgrep -u mike -x compiz | head -1)
echo "   after ${i} s: compiz ${n:-none}, unity7 $($U show -p ActiveState -p SubState -p NRestarts unity7.service | xargs); $(lockstate)"
J=$(journalctl -q --no-pager --since "@$since" _UID=1000)
echo "$J" | grep -E "unity7.service: (Main process exited|Scheduled restart|Failed with)" | sed 's/^/   journal: /'
echo "   'already has a window manager' lines: $(echo "$J" | grep -c 'already has a window manager'); unity7 status=1 lines: $(echo "$J" | grep -c 'unity7.service: Main process exited, code=exited, status=1')"
