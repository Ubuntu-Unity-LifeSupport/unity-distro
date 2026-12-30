#!/bin/bash
# force.sh TIMES - target, own test machine: at the login screen the process that waits for the password gets SIGTERM a moment before LightDM itself (as systemd's own order can be), then the service is stopped
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
S true
for r in $(seq "$1"); do
  S systemctl reset-failed lightdm 2>/dev/null; S systemctl start lightdm
  for i in $(seq 60); do ps -C nm-applet -o pid= > /dev/null && break; sleep 1; done; sleep 12
  bash ~/p4/s.sh gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 > /dev/null 2>&1; sleep 8
  main=$(systemctl show lightdm -p MainPID --value)
  child=$(ps -eo pid=,ppid=,lstart=,args= | awk -v m="$main" '$2 == m && /session-child/ {print $1}' | tail -1)
  b=$(date +%s.%N); S sh -c "kill -TERM $child; systemctl stop lightdm"; e=$(date +%s.%N)
  python3 -c "print('$r: password process $child of $main, stop took %.1f s, result $(systemctl show lightdm -p Result --value)' % ($e-$b))"
done
S systemctl reset-failed lightdm 2>/dev/null; S systemctl start lightdm; date -u +%T
