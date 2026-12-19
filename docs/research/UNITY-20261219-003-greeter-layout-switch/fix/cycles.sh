#!/bin/bash
# cycles.sh N - UNITY-20261219-003 on target2 (as mike over ssh, sudo): N lock/unlock cycles of the mike session
# through light-locker (loginctl lock-session, then loginctl unlock-session and chvt 7). For each: seconds from the
# lock request until a lightdm-gtk-greeter runs, the greeter X server's xkb options, and the greeter-setup-script's
# run time from lightdm.log ("Launching process" to "Exit status"). At the end: leftover processes of the script or
# setxkbmap. Read-only apart from the lock/unlock itself.
set -u
N=${1:-10}
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}' | head -1)
echo "== cycles $N $(date -u +%FT%TZ) boot $(uptime -s); session $S; unity-session $(dpkg-query -W -f='${Version}' unity-session)"
for i in $(seq 1 $N); do
  t0=$(date +%s.%N); loginctl lock-session $S
  for k in $(seq 1 100); do pgrep -x lightdm-gtk-gre >/dev/null && break; sleep 0.2; done
  up=$(echo "$(date +%s.%N) - $t0" | bc | cut -c1-5); sleep 2
  a=$(sudo sh -c 'ls -d /var/run/lightdm/root/:*' | tail -1)
  o=$(sudo env DISPLAY=${a##*/} XAUTHORITY=$a setxkbmap -query 2>/dev/null | awk '/options/{print $2}')
  h=$(sudo awk '/Launching process [0-9]+: \/usr\/libexec\/unity-session-greeter-keyboard/{gsub(/[\[\]+s]/,"",$1); s=$1} /Exit status of \/usr\/libexec\/unity-session-greeter-keyboard/{gsub(/[\[\]+s]/,"",$1); e=$1} END{printf "%.2f", e-s}' /var/log/lightdm/lightdm.log)
  loginctl unlock-session $S; sudo chvt 7; sleep 3
  echo "  $i: greeter after ${up} s, display ${a##*/} options ${o:-none}, hook ${h} s, after unlock LockedHint $(loginctl show-session $S -p LockedHint --value)"
done
echo "  leftovers: greeter-keyboard $(pgrep -f -x '/bin/sh /usr/libexec/unity-session-greeter-keyboard' | wc -l), setxkbmap $(pgrep -x setxkbmap | wc -l), timeout $(pgrep -x timeout | wc -l)"
