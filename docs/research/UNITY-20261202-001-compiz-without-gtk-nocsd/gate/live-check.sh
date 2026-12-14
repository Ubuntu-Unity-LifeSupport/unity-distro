#!/bin/bash
# live-check.sh STEP - UNITY-20261202-001 on target2 from Clean-2 (as mike over ssh): the published gtk-nocsd +unity7.
#   install  live archive source; libgtk-nocsd0 and unity from it; versions, dpkg -V, the downloaded deb's sha256
#   session  after a cold start: compiz inert (SigCgt, no watcher, journal line), an app from the session keeps NoCSD
set -u
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -D -m644 /home/mike/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
    'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
  sudo apt-get update -q > /home/mike/p1/upd.log 2>&1; echo "  update rc=$?"
  apt-cache policy libgtk-nocsd0 | sed -n '1,3p' | sed 's/^/  /'
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q libgtk-nocsd0 unity > /home/mike/p1/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W libgtk-nocsd0 unity | sed 's/^/  /'
  sudo dpkg -V libgtk-nocsd0; echo "  dpkg -V rc=$?"
  sha256sum /var/cache/apt/archives/libgtk-nocsd0_4.8-1+unity7_amd64.deb | sed 's/^/  /'
  ;;
session)
  cp=$(pgrep -x compiz | head -1)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized)"
  echo "  compiz ${cp:-none}, age $(ps -o etimes= -p "$cp" | tr -d ' ') s; unity7 $(systemctl --user show unity7.service -p NRestarts -p ActiveState | xargs)"
  sig=$(awk '/^SigCgt/ {print $2}' /proc/$cp/status); echo "  SigCgt $sig; SIGSEGV caught: $(( (0x$sig >> 10) & 1 ))"
  echo "  watcher of compiz: $(ps -eo args | grep -F libgtk-nocsd | grep -c -E '[l]d-linux.* /usr/bin/compiz$')"
  echo "  journal: $(journalctl --user -b --no-pager -q -u unity7.service | grep -c 'GTK-NoCSD: inactive in compiz') 'inactive in compiz' lines"
  p=$(pgrep -x nemo-desktop | head -1)
  [ -n "$p" ] && echo "  nemo-desktop $p maps libgtk-nocsd: $(grep -c libgtk-nocsd /proc/$p/maps), its watcher: $(ps -eo args | grep -c -E '[l]d-linux.*libgtk-nocsd.*nemo-desktop')"
  ;;
esac
