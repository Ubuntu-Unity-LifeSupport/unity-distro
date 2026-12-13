#!/bin/bash
# live-check.sh STEP - UNITY-20261212-023 on target2 from Clean-2 (as mike over ssh): the published unity +unity19.
#   install  live archive source; unity and its stack from it; versions, dpkg -V, the downloaded debs' sha256
#   session  after a cold start: compiz running, its age, unity7 restarts, the panel screenshot
set -u
V=7.7.1+26.04.20260306-0ubuntu3+unity19
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -D -m644 /home/mike/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
    'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
  sudo apt-get update -q > /home/mike/p1/upd.log 2>&1; echo "  update rc=$?"
  apt-cache policy unity | sed -n '1,3p' | sed 's/^/  /'
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q unity > /home/mike/p1/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets libgtk-nocsd0 | sed 's/^/  /'
  sudo dpkg -V unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets; echo "  dpkg -V rc=$?"
  for f in unity_${V}_amd64 libunity-core-6.0-9_${V}_amd64 unity-services_${V}_amd64 unity-schemas_${V}_all unity-uwidgets_${V}_all; do
    sha256sum /var/cache/apt/archives/$f.deb | sed 's/^/  /'
  done
  ;;
session)
  cp=$(pgrep -x compiz | head -1)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized)"
  echo "  $(dpkg-query -W -f='unity ${Version}' unity); compiz ${cp:-none}, age $( [ -n "$cp" ] && ps -o etimes= -p "$cp" | tr -d ' ') s; unity7 $(systemctl --user show unity7.service -p NRestarts -p ActiveState | xargs)"
  sudo dmesg | grep -c -E 'compiz\[[0-9]+\]: segfault' | sed 's/^/  compiz segfaults this boot: /'
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
  gnome-screenshot -f /home/mike/p1/live-session.png 2>/dev/null; echo "  screenshot rc=$?"
  ;;
esac
