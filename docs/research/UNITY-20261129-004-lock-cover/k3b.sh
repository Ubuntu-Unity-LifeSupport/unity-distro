#!/bin/bash
# k3b.sh NAME - UNITY-20261129-004 on target-desktop (as mike over ssh). The marker window (xterm) must be up. Locks the
# seat0 session of mike with `loginctl lock-session` and samples every 0.1 s for 4 s, then every 0.5 s to 16 s:
# time, VT, LockedHint, and the number of viewable windows of light-locker (xdotool --onlyvisible --class) on :0.
# Private evidence: ~/k3/NAME/samples.txt, system.log.
set -u
name=$1
d=~/k3/$name; mkdir -p $d
c=$(pgrep -nx compiz)
mapfile -t envs < <(tr '\0' '\n' < /proc/$c/environ)
export $(printf '%s\n' "${envs[@]}" | grep -E '^(DISPLAY|XAUTHORITY)=')
sid=$(loginctl list-sessions --no-legend | awk '$3 == "mike" && $4 == "seat0" {print $1}' | head -1)
xdotool mousemove 600 400; sleep 0.3; xdotool mousemove 640 420
sudo dbus-monitor --system "interface='org.freedesktop.login1.Session'" "interface='org.freedesktop.login1.Manager',member='LockSession'" > $d/system.log 2>&1 & m=$!
sleep 1
s() { echo "$(date +%T.%3N) VT $(sudo fgconsole) LockedHint $(loginctl show-session $sid -p LockedHint --value) ll-windows $(xdotool search --onlyvisible --class light-locker 2> /dev/null | wc -l)" >> $d/samples.txt; }
s
echo "session $sid; lock at $(date +%T.%3N)" > $d/trigger.txt
loginctl lock-session $sid &
for i in $(seq 40); do s; sleep 0.1; done
for i in $(seq 24); do s; sleep 0.5; done
sudo kill $m 2> /dev/null
