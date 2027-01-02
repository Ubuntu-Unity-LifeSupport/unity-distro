#!/bin/bash
# gone.sh TAG N gone|there - target, as mike over ssh (UNITY-20261229-008, rows R2 and R3): N logins; our own program p8, started by
# cinnamon-session (Delay, AutoRestart), is killed by a plain signal after its file was moved away ("gone") or not ("there")
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C
cd ~/p4 || exit 1
A=~/.config/autostart/p8.desktop
mkdir -p ~/.config/autostart
printf '[Desktop Entry]\nType=Application\nName=p8\nExec=/home/mike/p4/p8.run\nX-GNOME-AutoRestart=true\nX-GNOME-Autostart-Delay=2\n' > $A
pidof8() { ps -eo pid=,args= | awk '/p8[.]run/{print $1}' | head -1; }
bash s.sh gsettings set org.cinnamon.SessionManager debug true
for i in $(seq 1 "$2"); do
  install -m 755 p8.py p8.run; rm -f p8.log
  S systemctl restart lightdm; sleep 8; for w in $(seq 1 110); do [ -s p8.log ] && [ -n "$(pidof8)" ] && break; sleep 1; done; sleep 4
  m=$(ps -C cinnamon-session-binary -o pid= | tr -d " "); [ -n "$m" ] || m=$(ps -eo pid=,args= | awk '/[c]innamon-session-binary/{print $1}' | head -1)
  p=$(pidof8); t=$(date +%s)
  [ "$3" = gone ] && mv p8.run p8.away
  kill -9 "$p"; sleep 6
  echo "$(date -u +%T) $1 login $i, file $3: session manager $m $([ -d /proc/$m ] && echo lives || echo GONE), p8 was $p, now '$(pidof8)'"
  S journalctl -q --no-pager -o cat --since "@$t" | grep -i "set over the top\|stop app: \|restarting session managed\|cinnamon-session.*signal\|dumped core" | cut -c1-260 | sed 's/^/      /'
done
rm -f $A p8.run p8.away; bash s.sh gsettings reset org.cinnamon.SessionManager debug
