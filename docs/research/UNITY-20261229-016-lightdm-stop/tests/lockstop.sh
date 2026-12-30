#!/bin/bash
# lockstop.sh N - target, as mike over ssh: with the user's session open and locked (light-locker, login screen on its own X server), the forced order: the password process gets SIGTERM just before the service is stopped
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
S true
for r in $(seq "$1"); do
  S systemctl reset-failed lightdm 2>/dev/null; S systemctl start lightdm
  for i in $(seq 60); do ps -C nm-applet -o pid= > /dev/null && break; sleep 1; done; sleep 15
  bash ~/p4/s.sh light-locker-command -l > /dev/null 2>&1; sleep 9
  s=$(loginctl list-sessions --no-legend | grep "mike.*seat0" | awk '{print $1}' | head -1)
  main=$(systemctl show lightdm -p MainPID --value)
  child=$(ps -eo pid=,ppid=,args= | awk -v m="$main" '$2 == m && /session-child/ {print $1}' | tail -1)
  echo "$r: $(loginctl show-session "$s" -p LockedHint), X servers $(ps -C Xorg -o pid= | wc -l), last password process $child of $main"
  b=$(date +%s.%N); S sh -c "kill -TERM $child; systemctl stop lightdm"; e=$(date +%s.%N)
  python3 -c "print('   stop took %.1f s, result $(systemctl show lightdm -p Result --value), X servers left $(ps -C Xorg -o pid= | wc -l), LightDM processes left $(ps -C lightdm -o pid= | wc -l)' % ($e-$b))"
done
S systemctl reset-failed lightdm 2>/dev/null; S systemctl start lightdm; date -u +%T
