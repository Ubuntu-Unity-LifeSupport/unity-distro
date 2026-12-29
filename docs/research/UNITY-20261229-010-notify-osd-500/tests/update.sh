#!/bin/bash
# update.sh DEB - target, as mike in a running session: is notify-osd still there after the package was updated? Volume key and notify-send before and after
export LC_ALL=C DEBIAN_FRONTEND=noninteractive XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
U='app-notify\x2dosd\x2dunity@autostart.service'
look() { echo "$1: $(dpkg-query -W notify-osd | tr '\t' ' '), pid $(ps -C notify-osd -o pid= | xargs), $(readlink "/proc/$(ps -C notify-osd -o pid= | awk 'NR==1{print $1}')/exe"), $(systemctl --user show "$U" -p ActiveState -p Result | xargs)"; bash ~/p4/s.sh timeout 8 notify-send "$1" >/dev/null 2>&1 && echo "   notify-send: ok" || echo "   notify-send: FAILS"; }
look before; S apt-get install -y --no-remove --allow-downgrades "$1" 2>&1 | grep "Setting up\|^E"; sleep 3; look after
