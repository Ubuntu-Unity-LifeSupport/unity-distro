#!/bin/bash
# ikm2.sh SCEN - UNITY-20261219-002 on target as mike, on an ACTIVE, unlocked session (checked before and after).
# SCEN: base | usd | ibus (peer stopped with SIGSTOP, always SIGCONT on exit)
#   switch: Activate('current', n) (desktop menu) and SetState('active', n) (lock-screen menu), then time until List
#   restart: systemctl --user restart, then List probed every 0.3 s for 35 s; reports first answer and longest wait
set -u
SCEN=${1:?scen}; OUT=$HOME/ikm/v2-$SCEN.log; mkdir -p $HOME/ikm
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user" {print $1}')
D=com.canonical.indicator.keyboard; O=/com/canonical/indicator/keyboard
now() { date +%s.%N; }
el() { echo "$(now) - $1" | bc | xargs printf "%.2f"; }
st() { echo "VT $(cat /sys/class/tty/tty0/active) Active $(loginctl show-session $S -p Active --value) LockedHint $(loginctl show-session $S -p LockedHint --value)"; }
list() { timeout 70 gdbus call --session -d $D -o $O -m org.gtk.Actions.List >/dev/null 2>&1; echo $?; }
PEER=""
case $SCEN in
  usd) PEER=$(pgrep -u mike -x unity-settings-) ;;
  ibus) PEER=$(pgrep -u mike -x ibus-daemon) ;;
esac
trap '[ -n "$PEER" ] && kill -CONT $PEER 2>/dev/null' EXIT
echo "== $SCEN $(date -u +%FT%T)Z indicator-keyboard $(dpkg-query -W -f='${Version}' indicator-keyboard) unity $(dpkg-query -W -f='${Version}' unity) peer ${PEER:-none}; before: $(st)" > $OUT
[ -n "$PEER" ] && kill -STOP $PEER
sw() { local m=$1; shift; local t0=$(now)
  timeout 70 gdbus call --session -d $D -o $O -m org.gtk.Actions.$m "$@" >/dev/null 2>&1; local a=$?
  local ta=$(el $t0); local r=$(list); local tl=$(el $t0)
  echo "$m $1 $2: rc=$a ${ta}s, List rc=$r at ${tl}s" >> $OUT; }
sw Activate current '[<uint32 1>]' '{}'
sw Activate current '[<uint32 0>]' '{}'
sw SetState active '<uint32 1>' '{}'
sw SetState active '<uint32 0>' '{}'
t0=$(now); timeout 120 systemctl --user restart indicator-keyboard.service; rc=$?; tr=$(el $t0)
first=""; maxw=0; at_max=0
while [ "$(echo "$(now) - $t0 < 35" | bc)" = 1 ]; do
  p=$(now); r=$(list); w=$(el $p)
  [ -z "$first" ] && [ "$r" = 0 ] && first=$(el $t0)
  [ "$(echo "$w > $maxw" | bc)" = 1 ] && { maxw=$w; at_max=$(echo "$p - $t0" | bc | xargs printf "%.2f"); }
  sleep 0.3
done
echo "restart rc=$rc ${tr}s; first answer at ${first:-none}s; longest wait ${maxw}s for a probe sent at +${at_max}s" >> $OUT
[ -n "$PEER" ] && kill -CONT $PEER
echo "after: $(st)" >> $OUT
cat $OUT
