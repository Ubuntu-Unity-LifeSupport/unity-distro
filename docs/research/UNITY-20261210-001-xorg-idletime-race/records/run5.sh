#!/bin/bash
# UNITY-20261210-001 (private) run 5: long quiet run, no input. Starts with the session unlocked and active on vt7;
# default settings (idle-delay 300), so the session locks after about 5 min and the greeter X takes over.
DUR=${1:-3000}; OUT=/tmp/u1001e; mkdir -p $OUT
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}')
X0=$2; X1=$3
loginctl unlock-session $S; sudo chvt 7; sleep 3
echo "start $(date -u +%FT%TZ) X0=$X0 X1=$X1 idle-delay $(gsettings get org.gnome.desktop.session idle-delay) $(loginctl show-session $S -p Active -p LockedHint | tr '\n' ' ') vt=$(cat /sys/class/tty/tty0/active)" > $OUT/info.txt
sudo timeout -s INT $DUR bpftrace --unsafe -B line /tmp/long.bt $X0 $X1 > $OUT/trace.txt 2>&1 &
T0=$(date +%s); prev=""
while [ $(( $(date +%s) - T0 )) -lt $((DUR - 5)) ]; do
  st="$(loginctl show-session $S -p Active -p IdleHint -p LockedHint | tr '\n' ' ') vt=$(cat /sys/class/tty/tty0/active)"
  [ "$st" != "$prev" ] && echo "$(( $(date +%s) - T0 )) $st" >> $OUT/states.txt && prev=$st
  sleep 2
done
wait
echo "end $(date -u +%FT%TZ)" >> $OUT/info.txt
