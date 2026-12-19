#!/bin/bash
# install.sh - UNITY-20261215-004 on target2 (as mike over ssh), after setup.sh: install the candidate's five runtime
# debs from ~/p1/debs with dpkg -i, then print versions, dpkg -V and the debs' sha256; disable the apt-daily timers
# for the test boots (they come back with Clean-2).
set -u
echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"
sudo dpkg -i /home/mike/p1/debs/*.deb > /home/mike/p1/dpkg-i.log 2>&1; echo "  dpkg -i rc=$?"
dpkg-query -W unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets | sed 's/^/  /'
for p in unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets; do sudo dpkg -V $p; echo "  dpkg -V $p rc=$?"; done
sha256sum /home/mike/p1/debs/*.deb | sed 's/^/  /'
sudo systemctl disable --now apt-daily.timer apt-daily-upgrade.timer 2>&1 | sed 's/^/  /'
