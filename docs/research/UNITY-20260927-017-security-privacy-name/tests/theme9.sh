#!/bin/bash
# theme9.sh - target: the size rows of the two small screens with Ambiance, and with Yaru-dark and text 1.25 times as large; everything put back
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu; I=org.gnome.desktop.interface; W=org.gnome.desktop.wm.preferences
echo "$(date -u +%FT%TZ) $(dpkg-query -W unity-control-center)"
bash s.sh gsettings set $I gtk-theme Ambiance; bash s.sh gsettings set $W theme Ambiance; sleep 3
for m in 1366x768 1280x800; do echo "== Ambiance $m ru"; bash size9.sh $m ru; done
[ "$1" = stop ] && exit
bash s.sh gsettings reset $I gtk-theme; bash s.sh gsettings reset $W theme; bash s.sh gsettings set $I text-scaling-factor 1.25; sleep 3
for m in 1366x768 1280x800; do echo "== text 1.25 $m ru"; bash size9.sh $m ru; done
[ "$1" = stop2 ] && exit
bash s.sh gsettings reset $I text-scaling-factor; sleep 2; bash s.sh gsettings reset com.canonical.Unity.Interface text-scale-factor; bash rows14.sh close
