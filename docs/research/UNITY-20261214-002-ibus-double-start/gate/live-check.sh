#!/bin/bash
# live-check.sh STEP - UNITY-20261214-002 on target2 from Clean-2 (as mike over ssh): the published
# unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu7+unity19.
#   install  the live archive and the Unity stack from it (setup.sh of this card, which installs unity-settings-daemon
#            from the archive), the exec trace (trace/install.sh); the candidate, the installed versions, dpkg -V and
#            the downloaded deb's sha256
#   session  after a cold start: check.sh on the boot's trace, then 3 lightdm restarts (cycles.sh): every session must
#            have 0 D-Bus-activated ibus-daemon and one --daemonize daemon with its panel in the session scope
set -u
V=15.04.1+21.10.20220802-0ubuntu7+unity19
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"
  bash /home/mike/p1/setup.sh > /home/mike/p1/setup.log 2>&1
  grep -E 'dirty|rc=' /home/mike/p1/setup.log | sed 's/^/ /'
  bash /home/mike/p1/install.sh | sed 's/^/  trace: /'
  apt-cache policy unity-settings-daemon | sed -n '1,3p' | sed 's/^/  /'
  dpkg-query -W unity-settings-daemon libunity-settings-daemon1 unity-settings-daemon-schemas unity unity-session ibus im-config | sed 's/^/  /'
  for p in unity-settings-daemon libunity-settings-daemon1 unity-settings-daemon-schemas; do sudo dpkg -V $p; echo "  dpkg -V $p rc=$?"; done
  sha256sum /var/cache/apt/archives/unity-settings-daemon_${V}_amd64.deb | sed 's/^/  /'
  ;;
session)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized)"
  bash /home/mike/p1/check.sh LIVE-boot 0 | sed 's/^/  /'
  bash /home/mike/p1/cycles.sh 1 3 | sed 's/^/  /'
  ;;
esac
