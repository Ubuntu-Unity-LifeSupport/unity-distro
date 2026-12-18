#!/bin/bash
# menuloop.sh N [WAIT] - UNITY-20261214-003 on target2 (as mike over ssh): how often the session menu of Unity's lock
# screen panel fails to open. N times: lock mike's seat0 session with loginctl (light-locker must be gone, so Unity
# locks), wait WAIT s (default 7, the delay lockswitch.sh used), click the session indicator, and 2 s later count the
# visible popup windows of unity-panel-service --lockscreen-mode wider than 50 px (an open menu is one, 220x87 at
# 1060,30); then Escape and unlock through logind. Clicks no menu item. Prints one line per run and the totals.
set -u
N=${1:?N}; WAIT=${2:-7}
export XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C
X() { DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool "$@"; }
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}')
echo "== menuloop $N wait $WAIT $(date -u +%FT%TZ) boot $(uptime -s); indicator-session $(dpkg-query -W -f='${Version}' indicator-session); session $S; light-locker $(pgrep -u mike -x light-locker || echo none); sessions: $(loginctl list-sessions --no-legend | awk '{print $1":"$3}' | tr '\n' ' ')"
ok=0; bad=0
for r in $(seq 1 $N); do
  loginctl lock-session $S; sleep $WAIT
  P=$(systemctl --user show -p MainPID --value unity-panel-service-lockscreen)
  X mousemove 1252 14 click 1; sleep 2
  n=0
  for w in $(X search --onlyvisible --pid $P 2>/dev/null); do
    [ "$(X getwindowgeometry $w | awk '/Geometry/{split($2,a,"x"); print a[1]}')" -gt 50 ] && n=$((n+1))
  done
  if [ $n -ge 1 ]; then ok=$((ok+1)); res=open; else bad=$((bad+1)); res=NOT-OPEN; fi
  echo "  run $r: panel pid $P, $res ($n popup)"
  X key Escape; sleep 1
  loginctl unlock-session $S; sleep 3
done
echo "  total: open $ok, not open $bad of $N"
