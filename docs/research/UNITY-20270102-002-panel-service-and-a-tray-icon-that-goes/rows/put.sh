#!/bin/bash
# put.sh FILE|package - guest: this unity-panel-service in the place of the package's (kept beside it), service started anew
D=/usr/lib/x86_64-linux-gnu/unity/unity-panel-service; R="echo 2020 | sudo -S -p ''"
[ -f $D.package ] || echo 2020 | sudo -S -p "" cp -p $D $D.package
[ "$1" = package ] && f=$D.package || f=$1
systemctl --user stop unity-panel-service; echo 2020 | sudo -S -p "" install -m 755 $f $D.new; echo 2020 | sudo -S -p "" mv $D.new $D; systemctl --user reset-failed unity-panel-service 2>/dev/null; systemctl --user start unity-panel-service; sleep 4
echo "$(date -u +%T) service $(pidof unity-panel-service) runs $(md5sum /proc/$(pidof unity-panel-service)/exe | cut -c1-8), package file $(md5sum $D.package | cut -c1-8)"
