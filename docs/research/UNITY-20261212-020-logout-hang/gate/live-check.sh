#!/bin/bash
# live-check.sh STEP - UNITY-20261212-020 on target2 from Clean-2 (as mike over ssh): the published unity-session 49.4+unity5.
#   install  live archive source; unity-session (and the Unity stack it pulls) from it; versions, dpkg -V, the downloaded
#            deb's sha256, the two drop-ins
#   session  after a cold start: compiz and the panel running, the units' properties, then one X loss (lightdm restart
#            under compiz >= 60 s old): unity7 exit 1 without a restart, the next unity7 started, no unity7 stop timeout
set -u
V=49.4+unity5
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -D -m644 /home/mike/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
    'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
  sudo apt-get update -q > /home/mike/p1/upd.log 2>&1; echo "  update rc=$?"
  apt-cache policy unity-session | sed -n '1,3p' | sed 's/^/  /'
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q unity unity-session > /home/mike/p1/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W unity-session unity cinnamon-session lightdm | sed 's/^/  /'
  sudo dpkg -V unity-session; echo "  dpkg -V unity-session rc=$?"
  sha256sum /var/cache/apt/archives/unity-session_${V}_all.deb | sed 's/^/  /'
  for f in /usr/lib/systemd/user/unity7.service.d/50-unity-session-no-restart-on-x-loss.conf \
           /usr/lib/systemd/user/unity-panel-service.service.d/50-unity-session-stop-timeout.conf; do
    echo "  $f:"; grep -v '^#' "$f" | sed 's/^/    /'
  done
  ;;
session)
  cp=$(pgrep -u mike -x compiz | head -1)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized)"
  echo "  $(dpkg-query -W -f='unity-session ${Version}' unity-session); compiz ${cp:-none}, age $( [ -n "$cp" ] && ps -o etimes= -p "$cp" | tr -d ' ') s"
  for u in unity7 unity-panel-service unity-panel-service-lockscreen; do
    echo "  $u: $(systemctl --user show -p ActiveState -p NRestarts -p RestartPreventExitStatus -p TimeoutStopUSec $u | xargs)"
  done
  sudo bash /home/mike/p1/xloss3.sh LIVE | sed 's/^/  /'
  ;;
esac
