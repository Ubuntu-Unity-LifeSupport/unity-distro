#!/bin/bash
# greeterloop.sh N [WAIT] [MODE] - UNITY-20261214-003 on target2 (as mike over ssh): the sequence of the one run whose
# lock screen session menu did not open (logs/59): each run follows a trip to the greeter. N times:
#   lock mike's seat0 session (light-locker gone, so Unity locks), wait WAIT s (default 7), click the session indicator,
#   count the lock screen panel's visible popups wider than 50 px (open menu = 1);
#   then go to the greeter: MODE "menu" (default) clicks Switch Account in that menu (or, if it did not open, Escape and
#   dm-tool); MODE "dmtool" presses Escape and runs XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 dm-tool
#   switch-to-greeter (for a build whose menu item does nothing);
#   wait 4 s, print the VT; unlock through logind, chvt 7, wait 4 s.
# Prints one line per run and the totals.
set -u
N=${1:?N}; WAIT=${2:-7}; MODE=${3:-menu}
export XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C
X() { DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool "$@"; }
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}')
echo "== greeterloop $N wait $WAIT mode $MODE $(date -u +%FT%TZ) boot $(uptime -s); indicator-session $(dpkg-query -W -f='${Version}' indicator-session); session $S; light-locker $(pgrep -u mike -x light-locker || echo none)"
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
  if [ "$MODE" = menu ] && [ $n -ge 1 ]; then how=menu; X mousemove 1169 47 click 1
  else how=dm-tool; X key Escape; sleep 1; XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 dm-tool switch-to-greeter; fi
  sleep 4
  echo "  run $r: panel pid $P, menu $res; to greeter by $how: VT $(cat /sys/class/tty/tty0/active)"
  loginctl unlock-session $S; sudo chvt 7; sleep 4
done
echo "  total: menu open $ok, not open $bad of $N; final VT $(cat /sys/class/tty/tty0/active), LockedHint $(loginctl show-session $S -p LockedHint --value)"
