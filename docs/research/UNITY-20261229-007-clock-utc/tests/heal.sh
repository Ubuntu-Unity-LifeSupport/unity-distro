#!/bin/bash
# heal.sh TRIES - target, AS ROOT: restart the clock while timedated ends, until
# the label is wrong after 2.5 s; then look every 5 s for 100 s, and what the bus and the journal say
source <(sed -n '/^export/p;/^u()/p;/^label()/,/^}/p' /home/mike/p4/tzfine.sh)
u systemctl --user daemon-reload
w=0
for t in $(seq 1 "$1"); do
  timedatectl show -p Timezone > /dev/null; p=$(systemctl show -p MainPID --value systemd-timedated.service)
  since=$(date '+%Y-%m-%d %H:%M:%S')
  u systemctl --user restart --no-block indicator-datetime.service; sleep 0.0$((24 + t % 22)); kill -TERM "$p"; sleep 2.5
  l=$(label); [ "${l%:*}" = "$(date +%H)" ] && continue
  w=$((w + 1)); echo "try $t, $((24 + t % 22)) ms: label $l, local $(date +%H:%M)"
  for i in $(seq 1 20); do
    sleep 5; l=$(label)
    [ "${l%:*}" = "$(date +%H)" ] && { echo "  right again after about $((i * 5 + 3)) s"; break; }
  done
  [ "${l%:*}" = "$(date +%H)" ] || echo "  still wrong after 100 s"
  journalctl -b --since "$since" --no-pager -o short-precise | grep -i "timedate\|timezone" | cut -c8-200 | head -12
  [ $w -ge 2 ] && break
done
echo "$t tries, $w wrong"
