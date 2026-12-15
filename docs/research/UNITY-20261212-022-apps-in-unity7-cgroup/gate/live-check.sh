#!/bin/bash
# live-check.sh STEP - UNITY-20261212-022 on target2 from Clean-2 (as mike over ssh): the published unity
# 7.7.1+26.04.20260306-0ubuntu3+unity21.
#   install  the live archive and the Unity stack from it (setup.sh of this card); the candidate, the installed
#            versions, dpkg -V, the downloaded unity deb's sha256 and the unity-session version (Breaks)
#   session  after a cold start: 7 applications from the dash, then an ordinary kill -SEGV of compiz (survive.sh LIVE)
set -u
V=7.7.1+26.04.20260306-0ubuntu3+unity21
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"
  bash /home/mike/p1/setup.sh > /home/mike/p1/setup.log 2>&1
  grep -E 'dirty|rc=' /home/mike/p1/setup.log | sed 's/^/ /'
  apt-cache policy unity | sed -n '1,3p' | sed 's/^/  /'
  dpkg-query -W unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets unity-session | sed 's/^/  /'
  for p in unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets; do sudo dpkg -V $p; echo "  dpkg -V $p rc=$?"; done
  sha256sum /var/cache/apt/archives/unity_${V}_amd64.deb | sed 's/^/  /'
  ;;
session)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized)"
  bash /home/mike/p1/survive.sh LIVE | sed 's/^/  /'
  ;;
esac
