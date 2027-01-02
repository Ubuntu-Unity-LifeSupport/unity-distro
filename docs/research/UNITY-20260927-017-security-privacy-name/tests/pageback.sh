#!/bin/bash
# pageback.sh - target, 1280x800: the page Security & Privacy by a click in the Russian overview, then back by the button; the place of the window each time
cd ~/p4 || exit 1; echo "$(date -u +%FT%TZ) $(dpkg-query -W unity-control-center)"; M() { echo 2020 | sudo -S -p "" python3 mouse.py "$1" "$2"; }
bash rows14.sh open ru >/dev/null; sleep 2; echo "-- overview"; bash s.sh python3 geo9.py; M 434 245; sleep 4; echo "-- page $(bash s.sh python3 title14.py)"; bash s.sh python3 geo9.py
M 330 119; sleep 3; echo "-- back $(bash s.sh python3 title14.py)"; bash s.sh python3 geo9.py
