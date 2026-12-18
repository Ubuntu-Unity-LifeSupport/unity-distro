#!/bin/bash
# cell.sh CELL N [WAIT] - UNITY-20261216-001 on target2 (as mike over ssh): N runs of one reproduction cell for the
# lock screen panel's session menu that does not open. Every run:
#   1. preconditions: Unity session older than 60 s, light-locker not running (Unity locks itself), VT 7, unlocked;
#   2. trip (cells A, B, D): lock, wait 5 s, LockedHint must be yes, click the session indicator (1252,14), and with a
#      popup click Switch Account (1169,47); the greeter must take the VT within 10 s (otherwise the run is not counted);
#      wait 4 s; return: A and D unlock-session + chvt 7 (the harness path of -003), B types mike's password into the
#      greeter (xdotool on the greeter's X display, the real user path); then the session must be back on VT 7 and
#      unlocked; cell C makes no trip;
#   3. measured lock: wait 7 s (as -003 between its return and the next lock), lock, wait WAIT s (default 5, as -003's
#      lockswitch.sh), LockedHint must be yes; cell D first clicks the sound indicator (1160,14), Escape;
#      click the session indicator, 2 s later count the lock screen panel's visible popups wider than 50 px;
#   4. Escape, unlock-session, wait 4 s.
# One line per run with UTC times; uncounted runs say why. Totals at the end.
# Passive: no probes; dbus-monitor and journals are started by the caller (observe.sh).
set -u
CELL=${1:?cell A|B|C|D}; N=${2:?N}; WAIT=${3:-5}
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
X() { DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool "$@"; }
vt() { cat /sys/class/tty/tty0/active; }
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
lh() { loginctl show-session $S -p LockedHint --value; }
popups() { local P=$1 n=0; for w in $(X search --onlyvisible --pid $P 2>/dev/null); do
  [ "$(X getwindowgeometry $w | awk '/Geometry/{split($2,a,"x"); print a[1]}')" -gt 50 ] && n=$((n+1)); done; echo $n; }
greeter_type() {  # type mike's password into the greeter on the active VT's X display
  local d a
  d=$(ps -eo args | awk '/^\/usr\/(lib\/xorg\/Xorg|bin\/X) /{for(i=1;i<=NF;i++) if($i ~ /^:[0-9]+$/) d=$i; for(i=1;i<=NF;i++) if($i=="-auth") a=$(i+1); for(i=1;i<=NF;i++) if($i ~ /^vt[0-9]+$/) v=$i; if(v=="vt'"$(vt | tr -d tty)"'") print d, a}' | tail -1)
  set -- $d; sudo DISPLAY=$1 XAUTHORITY=$2 xdotool type --delay 80 2020; sleep 0.5; sudo DISPLAY=$1 XAUTHORITY=$2 xdotool key Return
}
p=$(pgrep -u mike -x light-locker) && { kill -TERM $p; sleep 3; }
echo "== cell $CELL N $N wait $WAIT $(date -u +%FT%TZ) boot $(uptime -s); session $S; unity $(dpkg-query -W -f='${Version}' unity); indicator-session $(dpkg-query -W -f='${Version}' indicator-session); light-locker $(pgrep -u mike -x light-locker || echo none)"
ok=0; bad=0; skip=0
for r in $(seq 1 $N); do
  why=""
  c=$(pgrep -u mike -x compiz | head -1); age=$(ps -o etimes= -p $c | tr -d ' ')
  [ "$age" -ge 60 ] || why="session $age s old"
  [ -z "$why" ] && [ "$(vt)" = tty7 ] && [ "$(lh)" = no ] || why="${why:-start not VT7/unlocked ($(vt), $(lh))}"
  trip="none"
  if [ -z "$why" ] && [ "$CELL" != C ]; then
    loginctl lock-session $S; sleep 5
    [ "$(lh)" = yes ] || why="trip: LockedHint $(lh)"
    P=$(systemctl --user show -p MainPID --value unity-panel-service-lockscreen)
    X mousemove 1252 14 click 1; sleep 2
    if [ -z "$why" ] && [ "$(popups $P)" -ge 1 ]; then
      X mousemove 1169 47 click 1
      for i in $(seq 1 50); do [ "$(vt)" != tty7 ] && break; sleep 0.2; done
      [ "$(vt)" != tty7 ] || why="trip: greeter did not take the VT"
    else why="${why:-trip: menu did not open before Switch Account}"; X key Escape; fi
    trip="$(vt)"; sleep 4
    if [ -z "$why" ]; then
      if [ "$CELL" = B ]; then greeter_type; else loginctl unlock-session $S; sudo chvt 7; fi
      for i in $(seq 1 50); do [ "$(vt)" = tty7 ] && [ "$(lh)" = no ] && break; sleep 0.2; done
      [ "$(vt)" = tty7 ] && [ "$(lh)" = no ] || why="return: VT $(vt), LockedHint $(lh)"
    fi
  fi
  if [ -n "$why" ]; then
    skip=$((skip+1)); echo "  run $r $(date -u +%T): NOT COUNTED ($why)"
    X key Escape; loginctl unlock-session $S; [ "$(vt)" = tty7 ] || sudo chvt 7; sleep 5; continue
  fi
  sleep 7
  t=$(date -u +%T.%N | cut -c1-12); loginctl lock-session $S; sleep $WAIT
  if [ "$(lh)" != yes ]; then skip=$((skip+1)); echo "  run $r $t: NOT COUNTED (measured lock: LockedHint $(lh))"; loginctl unlock-session $S; sleep 4; continue; fi
  P=$(systemctl --user show -p MainPID --value unity-panel-service-lockscreen)
  if [ "$CELL" = D ]; then X mousemove 1160 14 click 1; sleep 2; snd=$(popups $P); X key Escape; sleep 1; else snd=-; fi
  tc=$(date -u +%T.%N | cut -c1-12); X mousemove 1252 14 click 1; sleep 2
  n=$(popups $P)
  if [ $n -ge 1 ]; then ok=$((ok+1)); res=open; else bad=$((bad+1)); res=NOT-OPEN; fi
  echo "  run $r: trip $trip; lock $t, click $tc, panel pid $P (since $(ps -o lstart= -p $P | awk '{print $4}')), sound $snd, session menu $res; sessions $(loginctl list-sessions --no-legend | awk '{print $1":"$3":"$5}' | tr '\n' ' ')"
  X key Escape; sleep 1; loginctl unlock-session $S; sleep 4
done
echo "  total cell $CELL: open $ok, NOT-OPEN $bad, not counted $skip of $N; final VT $(vt), LockedHint $(lh)"
