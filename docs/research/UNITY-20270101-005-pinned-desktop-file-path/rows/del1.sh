#!/bin/bash
# del1.sh TAG N - target, as mike over ssh (UNITY-20270101-005): N logins; only the file in /opt is deleted in the running session, 20 s later looked whether its pin is gone; then the one in ~/.local
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C; cd ~/p4 || exit 1
D=$(bash s.sh xdg-user-dir DESKTOP); G="bash s.sh gsettings"; K="com.canonical.Unity.Launcher favorites"
has() { $G get $K | grep -q "$1" && echo STAYS || echo gone; }
for i in $(seq 1 $2); do
  bash pin.sh files > /dev/null
  $G set $K "['application://unity-control-center.desktop', 'application://$D/p5-desk.desktop', 'application:///opt/p5/p5-opt.desktop', 'application://p5-own.desktop', 'unity://running-apps', 'unity://devices']"
  sleep 1; S systemctl restart lightdm; sleep 50
  a=$(has p5-opt); S rm /opt/p5/p5-opt.desktop; ls /opt/p5 | wc -l | tr '\n' ' '
  sleep 8; b=$(has p5-opt); sleep 12; c=$(has p5-opt); rm ~/.local/share/applications/p5-own.desktop; sleep 15
  echo "$(date -u +%T) $1 login $i: before $a; /opt deleted: after 8 s $b, after 20 s $c; ~/.local deleted: after 15 s $(has p5-own); desktop kept: $(has p5-desk)"
done
