#!/bin/bash
# apttest.sh - UNITY-20261212-022 packaging test of `Breaks: unity-session (<< 49.4+unity6)` and the versioned
# Recommends, on target2 (as mike over ssh, with sudo), with the gate build unity debs (+unity21) in ~/p1/gate and the live
# archive (which has unity-session 49.4+unity5 and +unity6). Each step prints the apt/dpkg result and the versions.
#   a) unity-session held back at +unity5, then `apt install` of the test unity debs: apt must upgrade unity-session
#      to +unity6 (the Breaks), not leave +unity5
#   b) unity-session +unity5 again, then plain `dpkg -i` of the test unity: dpkg must refuse (Breaks)
#   c) unity-session removed, then `apt install` of the test unity debs: must work without unity-session
set -u
cd ~/p1/gate || exit 1
DEBS="./unity_*.deb ./libunity-core-6.0-9_*.deb ./unity-services_*.deb ./unity-schemas_*.deb ./unity-uwidgets_*.deb"
V19=7.7.1+26.04.20260306-0ubuntu3+unity20  # the live unity before this one (name kept)
apt_() { sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=300 -y -q "$@"; }
state() { echo "   now: $(dpkg-query -W -f='${Package} ${Version} ${db:Status-Abbrev}\n' unity unity-session 2>/dev/null | tr '\n' ';')"; }
echo "== apttest $(date -u +%FT%TZ) boot $(uptime -s)"
echo "-- a) unity +unity20 and unity-session +unity5 installed, then apt install of the test unity"
apt_ install --allow-downgrades unity=$V19 libunity-core-6.0-9=$V19 unity-services=$V19 unity-schemas=$V19 unity-uwidgets=$V19 unity-session=49.4+unity5 > /tmp/apt-a0.log 2>&1; echo "   setup rc=$?"; state
apt_ install --allow-downgrades $DEBS > /tmp/apt-a.log 2>&1; echo "   apt install rc=$?"; grep -E "^(The following packages will be upgraded|Следующие пакеты будут обновлены|  unity-session)|unity-session" /tmp/apt-a.log | head -4 | sed 's/^/   apt: /'; state
echo "-- b) unity-session back to +unity5 (with unity +unity20), then dpkg -i of the test unity"
apt_ install --allow-downgrades unity=$V19 libunity-core-6.0-9=$V19 unity-services=$V19 unity-schemas=$V19 unity-uwidgets=$V19 unity-session=49.4+unity5 > /tmp/apt-b0.log 2>&1; echo "   setup rc=$?"; state
sudo dpkg -i ./unity_*.deb ./libunity-core-6.0-9_*.deb ./unity-services_*.deb ./unity-schemas_*.deb ./unity-uwidgets_*.deb > /tmp/dpkg-b.log 2>&1; echo "   dpkg -i rc=$?"; grep -i -E "break|наруш|unity-session" /tmp/dpkg-b.log | head -4 | sed 's/^/   dpkg: /'; state
apt_ install --allow-downgrades unity=$V19 libunity-core-6.0-9=$V19 unity-services=$V19 unity-schemas=$V19 unity-uwidgets=$V19 > /tmp/apt-b1.log 2>&1; echo "   restore unity +unity20 rc=$?"
echo "-- c) unity-session removed, then apt install of the test unity"
apt_ remove unity-session > /tmp/apt-c0.log 2>&1; echo "   remove unity-session rc=$?"; grep -E "^  " /tmp/apt-c0.log | head -3 | sed 's/^/   removed: /'; state
apt_ install --allow-downgrades --no-install-recommends $DEBS > /tmp/apt-c.log 2>&1; echo "   apt install (no recommends) rc=$?"; state
apt_ install unity-session > /tmp/apt-c1.log 2>&1; echo "   reinstall unity-session rc=$?"; state
