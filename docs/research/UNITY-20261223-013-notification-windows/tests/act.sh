#!/bin/bash
# act.sh DEB - target: install a test package of notify-osd and start it in the session
echo 2020 | sudo -S -p "" dpkg -i ~/p4/$1 2>&1 | grep -i "error\|setting up"
export XDG_RUNTIME_DIR=/run/user/1000
systemctl --user daemon-reload
systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 1; ps -C notify-osd -o pid=,args=
