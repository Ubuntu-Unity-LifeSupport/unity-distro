#!/bin/bash
# install.sh - UNITY-20261214-003 on target2 (as mike over ssh), on the live stack of setup.sh: installs the gated
# indicator-session deb copied to ~/p1, prints its sha256, the installed version and dpkg -V. The running service is
# replaced by the next session start (the caller restarts lightdm afterwards).
set -u
D=~/p1/indicator-session_17.3.20+21.10.20210613.1-0ubuntu5+unity2_amd64.deb
echo "== install $(date -u +%FT%TZ) boot $(uptime -s)"
sha256sum "$D" | sed 's/^/  /'
sudo dpkg -i "$D" > ~/p1/dpkg-i.log 2>&1; echo "  dpkg -i rc=$?"
dpkg-query -W indicator-session | sed 's/^/  /'
sudo dpkg -V indicator-session; echo "  dpkg -V indicator-session rc=$?"
