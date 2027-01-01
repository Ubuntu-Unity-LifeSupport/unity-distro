#!/bin/bash
# r8.sh - target, as mike over ssh, row R8: an ordinary logout with a kept "sh -c" loop running; how long, does the loop end with the session
cd ~/p4 || exit 1
export LC_ALL=C
A=~/.config/autostart/zzloop.desktop
printf '[Desktop Entry]\nType=Application\nName=zzloop\nExec=sh -c "while sleep 7.5; do : \\\\$HOME; done"\n' > $A
for i in 1 2 3; do
  bash login.sh; l=$(ps -eo pid=,args= | awk '/while sleep 7[.]5/ && !/awk/{print $1}' | tr '\n' ' ')
  m=$(ps -eo pid=,args= | awk '/[c]innamon-session-binary/{print $1}' | head -1); t=$(date +%s.%N)
  bash s.sh gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 > /dev/null
  for w in $(seq 1 400); do [ -d /proc/$m ] || break; sleep 0.1; done; e=$(date +%s.%N); sleep 3
  echo "logout $i: loop pids '$l', session manager gone after $(python3 -c "print('%.1f' % ($e - $t))") s, loop afterwards '$(ps -eo pid=,args= | awk '/while sleep 7[.]5/ && !/awk/{print $1}' | tr '\n' ' ')'"
done
rm -f $A; bash login.sh
echo 2020 | sudo -S -p "" journalctl -q --no-pager -o cat --since "-5 min" | grep -i "cinnamon-session.*\(critical\|assert\)\|GError set\|dumped core" | sort | uniq -c | head -5
ls -la --time-style=+%F_%T /var/crash | grep cinnamon
