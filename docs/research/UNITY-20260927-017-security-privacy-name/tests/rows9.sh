#!/bin/bash
# rows9.sh - target: System Settings in Russian, Ukrainian, English: names in the overview, the search, the window's name on the page Security & Privacy and on Sharing
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
echo "$(date -u +%FT%TZ) $(dpkg-query -W unity-control-center)"; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0
for l in ru:конф uk:конф en_US:priv; do L=${l%%:*}
  echo "== $L"; bash rows14.sh open "$L" > /dev/null; bash rows14.sh names
  echo "-- search ${l#*:}"; bash s.sh python3 title14.py find "${l#*:}"; sleep 3; bash rows14.sh names
  for p in activity-log-manager sharing appearance; do bash rows14.sh open "$L" "$p" > /dev/null; echo "-- page $p: window $(bash s.sh python3 title14.py)"; done
done
bash rows14.sh close
