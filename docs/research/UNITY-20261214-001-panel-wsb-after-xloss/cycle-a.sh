#!/bin/bash
# cycle-a.sh N [PREFIX] - UNITY-20261214-001 arm A, one cycle (tag PREFIX N, default A), on builder: wait until the seat0 session is at least 60 s old,
# Logout(1) through logout.sh, wait up to 3 s for the session to leave seat0, `systemctl restart lightdm` (autologin
# starts the next session), then result.sh for this logout. Each ssh call is short and exits.
set -u
N=$1; X=${2:-A}
until a=$(timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 'c=$(pgrep -u mike -x compiz | head -1); [ -n "$c" ] && ps -o etimes= -p $c | tr -d " "' 2>/dev/null) && [ -n "$a" ] && [ "$a" -ge 60 ]; do sleep 5; done
timeout 30 ssh target2 "sudo bash ~/p1/logout.sh $X$N" | head -1
for i in $(seq 6); do
  sleep 0.5
  s=$(timeout 10 ssh target2 'loginctl list-sessions --no-legend | awk "\$4==\"seat0\" && \$3==\"mike\"" | wc -l')
  [ "$s" = 0 ] && break
done
timeout 30 ssh target2 'sudo systemctl restart lightdm' > /dev/null 2>&1
timeout 150 ssh target2 "sudo bash ~/p1/result.sh $X$N" | head -1
