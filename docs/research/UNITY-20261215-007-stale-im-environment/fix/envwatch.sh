#!/bin/bash
# envwatch.sh SECONDS - UNITY-20261215-007 on target2 (as mike over ssh, from a session that keeps the user manager):
# poll the user manager's environment every 0.1 s for SECONDS and print each change of an input-method variable with
# its time, plus the mike processes started within 1 s before the change (comm and the parent's comm). Read-only.
set -u
D=${1:-90}
V='GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS|CLUTTER_IM_MODULE|SDL_IM_MODULE'
end=$(( $(date +%s) + D )); prev=""
echo "== envwatch ${D}s from $(date -u +%T.%N | cut -c1-12)"
while [ $(date +%s) -lt $end ]; do
  cur=$(systemctl --user show-environment 2>/dev/null | grep -E "^($V)=" | sort | tr '\n' ' ')
  if [ "$cur" != "$prev" ]; then
    now=$(date +%s)
    echo "$(date -u +%T.%N | cut -c1-12) manager: ${cur:-<none>}"
    ps -u mike -o lstart=,pid=,ppid=,comm= --sort=start_time 2>/dev/null | while read -r a b c d e p pp cm; do
      t=$(date -d "$a $b $c $d $e" +%s 2>/dev/null || echo 0)
      [ $(( now - t )) -le 1 ] && echo "    started: $cm ($p, parent $(cat /proc/$pp/comm 2>/dev/null))"
    done
    prev=$cur
  fi
  sleep 0.1
done
