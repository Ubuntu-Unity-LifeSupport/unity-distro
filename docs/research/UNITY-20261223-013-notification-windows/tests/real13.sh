#!/bin/bash
# real13.sh install|rows|lock - target, as mike over ssh: the built package of UNITY-20261223-013
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
D=~/p4/notify-osd_0.9.35+20.04.20191129-3+unity5_amd64.deb
fresh() { systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 2; }
case $1 in
install)
  sha256sum $D; S env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove $D 2>&1 | grep "Setting up\|^E"
  dpkg --verify notify-osd && echo "verify clean"; S systemctl restart lightdm; sleep 60; ps -C notify-osd -o pid=,lstart=,args=
  want=$(dpkg-deb --fsys-tarfile $D | tar -xO ./usr/libexec/notify-osd | sha256sum | cut -c1-64); have=$(sha256sum /proc/$(ps -C notify-osd -o pid= | xargs)/exe | cut -c1-64)
  dpkg-query -W notify-osd; [ "$want" = "$have" ] && echo "the running program is the one in the package" || { echo "WRONG PROGRAM RUNS"; exit 1; } ;;
published) S env DEBIAN_FRONTEND=noninteractive apt-get install -y --allow-downgrades --no-remove notify-osd=0.9.35+20.04.20191129-3+unity3 2>&1 | grep "Setting up\|^E"; S systemctl restart lightdm; sleep 60 ;;
rows)
  echo "== updated five times a second, notify-osd started anew each time"
  for n in 1 2 3 4 5; do fresh; bash ~/p4/r13.sh update 9; sleep 3; S python3 ~/p4/mouse.py 1012 280; sleep 7; echo "$n button: $(grep -v sent ~/p4/r13-update.txt | xargs)"; done
  for n in 1 2 3 4 5; do fresh; bash ~/p4/r13.sh update 9; sleep 3; S python3 ~/p4/mouse.py 1250 218; sleep 7; echo "$n cross: $(grep -v sent ~/p4/r13-update.txt | xargs)"; done
  fresh; echo "== typing while messages come"; S python3 ~/p4/keys13.py 12 2>&1 | grep -v Warning | tail -3
  fresh; echo "== clicks on a dialog while messages are open"; bash ~/p4/clicks.sh 2>&1 | grep "==\|toggled"
  fresh; echo "== long text with a default action"; bash ~/p4/more13.sh; sleep 40
  fresh; echo "== a waiting bubble replaced by a window"; bash ~/p4/r13.sh queued 32; sleep 34; cat ~/p4/r13-queued.txt
  fresh; echo "== full screen"; bash ~/p4/s.sh python3 ~/p4/full13.py 2>&1 | grep -v Warning
  echo "== plain bubbles and the end"; bash ~/p4/s.sh notify-send Plain bubble && echo "notify-send: ok"
  systemctl --user show 'app-notify\x2dosd\x2dunity@autostart.service' -p ActiveState -p NRestarts | xargs; date -u +%T ;;
stays) fresh; bash ~/p4/r13.sh resident 40; sleep 2; S python3 ~/p4/mouse.py 1012 280; sleep 1 ;;
stays2) cat ~/p4/r13-resident.txt; echo "(after space, space, Enter, space)"; S python3 ~/p4/mouse.py 1182 280; S python3 ~/p4/mouse.py 1250 218; sleep 1; tail -n +3 ~/p4/r13-resident.txt ;;
lock)
  fresh; bash ~/p4/r13.sh resident 120; sleep 2; date -u +%T ;;
esac
