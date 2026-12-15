#!/bin/bash
# xloss.sh N - UNITY-20261214-001 DC test 5, on target2 (as mike over ssh, sudo): N rounds of X loss under a session at
# least 60 s old (`systemctl restart lightdm`, the next session by autologin). After all rounds, from the user journal
# since the first round: auto-restarts per unit, start-limit-hit, stop-sigterm timeouts, longest unit stop after each X
# loss, and how long after each next graphical-session.target bamfdaemon started.
set -u
export LC_ALL=C
t0=$(date '+%F %T')
for i in $(seq 1 "$1"); do
  until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
  echo "   round $i: X loss (restart lightdm) at uptime $(cut -d' ' -f1 /proc/uptime), session compiz age $(ps -o etimes= -p $p | tr -d ' ') s"
  sudo systemctl restart lightdm; sleep 15
done
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 30 ]; do sleep 5; done
J=$(sudo journalctl _UID=1000 --since "$t0" --no-pager -o short-monotonic)
echo "== xloss $(date -u +%FT%TZ): unity-session $(dpkg-query -W -f='${Version}' unity-session)"
echo "   scheduled restarts: $(echo "$J" | grep -o -E '[^ ]+\.service: Scheduled restart' | sed 's/: Sch.*//' | sort | uniq -c | tr '\n' ' ')"
echo "   start-limit-hit: $(echo "$J" | grep -c start-limit-hit); stop-sigterm timeouts: $(echo "$J" | grep -c "stop-sigterm' timed out") $(echo "$J" | grep "stop-sigterm' timed out" | grep -o '[^ ]*\.service' | tr '\n' ' ')"
echo "   bamf after each graphical-session.target: $(echo "$J" | awk 'match($0,/^\[ *[0-9.]+\]/){t=substr($0,2,RLENGTH-2)+0} /Reached target graphical-session.target/{g=t} /Started bamfdaemon.service/{if(g) printf "+%.1f s ", t-g; g=0}')"
echo "   longest stops: $(echo "$J" | awk 'match($0,/^\[ *[0-9.]+\]/){t=substr($0,2,RLENGTH-2)+0} match($0,/Stopping [^ ]+\.service/){u=substr($0,RSTART+9,RLENGTH-9); s[u]=t} match($0,/Stopped [^ ]+\.service/){u=substr($0,RSTART+8,RLENGTH-8); if(u in s){d=t-s[u]; if(d>m[u]) m[u]=d; delete s[u]}} END{for(u in m) printf "%.2f %s\n", m[u], u}' | sort -rn | head -3 | tr '\n' ';')"
