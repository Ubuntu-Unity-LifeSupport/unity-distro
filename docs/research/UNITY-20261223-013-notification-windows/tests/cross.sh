#!/bin/bash
# cross.sh - target: the package again, then the cross five times on a message updated five times a second (notify-osd started anew each time), then one that stays
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
fresh() { systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 2; }
S env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ~/p4/notify-osd_0.9.35+20.04.20191129-3+unity5_amd64.deb 2>&1 | grep "Setting up\|^E"
S systemctl restart lightdm; sleep 60; ps -C notify-osd -o pid=,lstart=
for n in 1 2 3 4 5; do fresh; bash ~/p4/r13.sh update 9; sleep 3; S python3 ~/p4/mouse.py 1250 218; sleep 7; echo "$n cross: $(grep -v "sent" ~/p4/r13-update.txt | xargs)"; done
fresh; bash ~/p4/r13.sh resident 40; sleep 2; S python3 ~/p4/mouse.py 1012 280; sleep 1
