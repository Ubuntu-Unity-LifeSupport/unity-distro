#!/bin/bash
# real13.sh install|rows|lock - target, as mike over ssh: the built package of UNITY-20261223-013
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
D=~/p4/notify-osd_0.9.35+20.04.20191129-3+unity5_amd64.deb
fresh() { systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 2; }
case $1 in
install)
  sha256sum $D; S env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove $D 2>&1 | grep "Setting up\|^E"
  dpkg --verify notify-osd && echo "verify clean"; S systemctl restart lightdm; sleep 60; ps -C notify-osd -o pid=,lstart=,args= ;;
rows)
  fresh; echo "== updated five times a second: button five times, cross five times; then one that stays"; bash ~/p4/upd.sh; sleep 24; cat ~/p4/r13-resident.txt
  fresh; echo "== typing while messages come"; S python3 ~/p4/keys13.py 12 2>&1 | grep -v Warning | tail -3
  fresh; echo "== clicks on a dialog while messages are open"; bash ~/p4/clicks.sh 2>&1 | grep "==\|toggled"
  fresh; echo "== long text with a default action"; bash ~/p4/more13.sh; sleep 40
  fresh; echo "== a waiting bubble replaced by a window"; bash ~/p4/r13.sh queued 32; sleep 34; cat ~/p4/r13-queued.txt
  fresh; echo "== full screen"; bash ~/p4/s.sh python3 ~/p4/full13.py 2>&1 | grep -v Warning
  echo "== plain bubbles and the end"; bash ~/p4/s.sh notify-send Plain bubble && echo "notify-send: ok"
  systemctl --user show 'app-notify\x2dosd\x2dunity@autostart.service' -p ActiveState -p NRestarts | xargs; date -u +%T ;;
lock)
  fresh; bash ~/p4/r13.sh resident 120; sleep 2; date -u +%T ;;
esac
