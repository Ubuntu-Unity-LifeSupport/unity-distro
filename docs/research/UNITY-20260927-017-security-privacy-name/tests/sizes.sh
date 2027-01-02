#!/bin/bash
# sizes.sh - target: size9.sh at four sizes of the screen, in Russian and English, with the version of the package
cd ~/p4 || exit 1; echo "$(date -u +%FT%TZ) $(dpkg-query -W unity-control-center)"
for m in 1280x800 1366x768 1440x900 1920x1080; do for l in ru en_US; do echo "== $m $l"; bash size9.sh $m $l; done; done
bash rows14.sh close; bash s.sh xrandr --output Virtual-1 --mode 1280x800
