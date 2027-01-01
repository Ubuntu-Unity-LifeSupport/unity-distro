#!/bin/bash
# del.sh TAG - target, as mike over ssh (UNITY-20270101-005): three pinned files of one's own (pins set by gsettings before a login, not by mouse), each deleted in a running session; is the pin taken away?
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C; cd ~/p4 || exit 1
D=$(bash s.sh xdg-user-dir DESKTOP); G="bash s.sh gsettings"; K="com.canonical.Unity.Launcher favorites"
bash pin.sh files > /dev/null
$G set $K "['application://unity-control-center.desktop', 'application://$D/p5-desk.desktop', 'application:///opt/p5/p5-opt.desktop', 'application://p5-own.desktop', 'unity://running-apps', 'unity://devices']"
sleep 1; S systemctl restart lightdm; sleep 45
bash pin.sh state "$1, after the login"
rm "$D/p5-desk.desktop" ~/.local/share/applications/p5-own.desktop; S rm /opt/p5/p5-opt.desktop; echo "$(date -u +%T) all three deleted"
for s in 10 20 30; do sleep 10; bash pin.sh state "$1, $s s after"; done
