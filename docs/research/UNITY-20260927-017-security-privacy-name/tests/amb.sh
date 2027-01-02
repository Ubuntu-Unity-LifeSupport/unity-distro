#!/bin/bash
# amb.sh - target: Ambiance, 1366x768; System Settings started five times right after a change of the theme or the screen; does it run, when is its window there
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu; I=org.gnome.desktop.interface; W=org.gnome.desktop.wm.preferences
echo "$(date -u +%FT%TZ) $(dpkg-query -W unity-control-center)"
for i in 1 2 3 4 5; do
  bash s.sh gsettings set $I gtk-theme Ambiance; bash s.sh gsettings set $W theme Ambiance; sleep 3
  bash s.sh xrandr --output Virtual-1 --mode 1366x768; sleep 5; bash rows14.sh open ru
  for t in 2 4 6; do sleep 2; echo "  $i, ${t} s later: pid $(ps -C unity-control-c -o pid=,stat=,etimes= | xargs) $(bash s.sh python3 geo9.py | grep frame)"; done
  bash s.sh gsettings reset $I gtk-theme; bash s.sh gsettings reset $W theme; bash s.sh xrandr --output Virtual-1 --mode 1280x800; sleep 3
done; bash rows14.sh close
echo 2020 | sudo -S -p "" journalctl -q --no-pager -o short --since "-4min" | grep -i "unity-control\|at-spi\|atk" | cut -c1-200 | tail -12; ls -l --time-style=+%F_%T /var/crash | grep "2027-01-02_0[4-9]"
