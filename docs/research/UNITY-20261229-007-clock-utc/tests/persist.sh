#!/bin/bash
# persist.sh - target, AS ROOT: make the wrong clock, then watch it for two minutes
source <(sed -n '/^export/p;/^u()/p;/^label()/,/^}/p' /home/mike/p4/tzfine.sh)
for t in $(seq 1 60); do
  timedatectl show -p Timezone > /dev/null; p=$(systemctl show -p MainPID --value systemd-timedated.service)
  u systemctl --user restart --no-block indicator-datetime.service; sleep 0.0$((26 + t % 12)); kill -TERM "$p"; sleep 2.5
  l=$(label); [ "${l%:*}" = "$(date +%H)" ] || break
done
echo "try $t: label $l, local $(date +%H:%M)"
for i in 1 2 3 4; do sleep 30; echo "+$((i * 30)) s: label $(label), local $(date +%H:%M)"; done
timedatectl show -p Timezone > /dev/null; sleep 2; echo "after somebody asked timedated: label $(label), local $(date +%H:%M)"
