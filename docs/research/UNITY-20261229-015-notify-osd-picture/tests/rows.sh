#!/bin/bash
# rows.sh DEB - test machine, as mike over ssh: the built package installed, a new login, then ordinary notifications with and without pictures
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
sha256sum "$1"
S env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove "$1" 2>&1 | grep "Setting up\|^E"
dpkg --verify notify-osd && echo "verify clean"
S systemctl restart lightdm; sleep 45
ps -C notify-osd -o pid=,lstart=,args=
for hint in image_data icon_data; do bash ~/p4/s.sh python3 ~/p4/picmem.py 200 $hint; done
bash ~/p4/s.sh notify-send "Plain" "after the pictures" && echo "notify-send: ok"
bash ~/p4/s.sh notify-send -i x-office-calendar "Icon" "by name" && echo "notify-send with an icon: ok"
systemctl --user show 'app-notify\x2dosd\x2dunity@autostart.service' -p ActiveState -p NRestarts | xargs
date -u +%T
