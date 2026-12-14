#!/bin/bash
# live-check.sh STEP - UNITY-20261214-008 on target2 from Clean-2 (as mike over ssh): the published unity-session 49.4+unity6.
#   install  the live archive; the Unity stack with unity-session from it (setup.sh of UNITY-20261212-022); the
#            candidate, the version, dpkg -V, the downloaded deb's sha256 and the drop-in
#   session  after a cold start: no app-gnome units; a test scope gets the drop-in and stops at logout (scopetest.sh)
set -u
V=49.4+unity6
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"
  bash /home/mike/p1/setup.sh > /home/mike/p1/setup.log 2>&1
  grep -E 'dirty|rc=' /home/mike/p1/setup.log | sed 's/^/ /'
  apt-cache policy unity-session | sed -n '1,3p' | sed 's/^/  /'
  dpkg-query -W unity-session unity | sed 's/^/  /'
  sudo dpkg -V unity-session; echo "  dpkg -V unity-session rc=$?"
  sha256sum /var/cache/apt/archives/unity-session_${V}_all.deb | sed 's/^/  /'
  grep -v '^#' /usr/lib/systemd/user/app-gnome-.scope.d/50-unity-session.conf | sed 's/^/    /'
  ;;
session)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized); app-gnome units: $(systemctl --user list-units --all --no-legend 'app-gnome-*' | wc -l)"
  sudo bash /home/mike/p1/scopetest.sh LIVE | sed 's/^/  /'
  ;;
esac
