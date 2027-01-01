#!/bin/bash
# forceboot.sh N - builder: a real restart of target from the login screen after a log-out, in the forced order; how long LightDM took to stop, from the journal of the boot before
T="ssh -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=3 target"
up() { for i in $(seq 120); do b=$($T cat /proc/sys/kernel/random/boot_id 2>/dev/null); [ -n "$b" ] && [ "$b" != "$1" ] && { echo "$b"; return 0; }; sleep 2; done; return 1; }
b=$($T cat /proc/sys/kernel/random/boot_id)
$T "echo 2020 | sudo -S -p '' systemctl restart lightdm"
for n in $(seq "$1"); do
  test -e ~/coordinator/PAUSE && { echo PAUSE; exit 1; }
  for i in $(seq 60); do $T 'ps -C nm-applet -o pid=' > /dev/null && break; sleep 1; done; sleep 45
  $T 'bash ~/p4/s.sh gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1' > /dev/null 2>&1
  for i in $(seq 40); do $T 'ps -C lightdm-gtk-gre -o pid=' > /dev/null && break; sleep 1; done; sleep 6
  $T 'm=$(systemctl show lightdm -p MainPID --value); c=$(ps -eo pid=,ppid=,args= | awk -v m="$m" "\$2 == m && /session-child/ {print \$1}" | tail -1); echo "'"$n"': password process $c of $m"; echo 2020 | sudo -S -p "" sh -c "kill -TERM $c; systemctl reboot"' 2>/dev/null
  b=$(up "$b") || { echo "$n: not up again"; exit 1; }
  $T "echo 2020 | sudo -S -p '' journalctl -b -1 -u lightdm --no-pager -o short-precise | grep -E 'Stopping|Stopped|timed out|Killing' | tail -2 | cut -c8-110"
done
date -u +%T
