#!/bin/bash
# k3.sh NAME DELAY - UNITY-20261129-004 on target-desktop (as mike over ssh). Shows a marker window (xterm, large
# text) in the session, moves the pointer (idle reset), waits DELAY s, then `loginctl lock-session` for the seat0
# session of mike. Samples VT and LockedHint every 0.5 s for 25 s and records LockSession/SetLockedHint/Lock on the
# system bus with timestamps. Output: ~/k3/NAME/{samples.txt,system.log,trigger.txt}. Private evidence.
set -u
name=$1; delay=$2
d=~/k3/$name; mkdir -p $d
c=$(pgrep -nx compiz)
mapfile -t envs < <(tr '\0' '\n' < /proc/$c/environ)
export $(printf '%s\n' "${envs[@]}" | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
sid=$(loginctl list-sessions --no-legend | awk '$3 == "mike" && $4 == "seat0" {print $1}' | head -1)
if ! pgrep -x xterm > /dev/null; then
  setsid env -i "${envs[@]}" xterm -geometry 40x6+200+200 -fa Monospace -fs 36 -e bash -c 'echo K3 MARKER; echo SESSION CONTENT; sleep 3600' > /dev/null 2>&1 < /dev/null &
  sleep 4
fi
xdotool mousemove 600 400; sleep 0.5; xdotool mousemove 640 420
sudo dbus-monitor --system "interface='org.freedesktop.login1.Session'" "interface='org.freedesktop.login1.Manager',member='LockSession'" > $d/system.log 2>&1 & m=$!
sleep $delay
echo "session $sid; lock at $(date +%T.%3N)" > $d/trigger.txt
loginctl lock-session $sid
for i in $(seq 50); do
  echo "$(date +%T.%3N) VT $(sudo fgconsole) LockedHint $(loginctl show-session $sid -p LockedHint --value)" >> $d/samples.txt
  sleep 0.5
done
sudo kill $m 2> /dev/null
