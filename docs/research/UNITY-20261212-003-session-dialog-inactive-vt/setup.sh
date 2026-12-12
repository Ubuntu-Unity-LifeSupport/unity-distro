#!/bin/bash
# setup.sh - UNITY-20261212-003: bring target2 from Clean-2 to the live stack plus the measurement tools.
# Run on target2 as mike; expects ~/p1/unity-distro.asc (the archive key from http://192.168.56.10:8080/).
set -u
echo "== setup $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
sudo install -D -m644 ~/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
  'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
sudo apt-get update -q > ~/p1/upd.log 2>&1; echo "  update rc=$?"
grep -h '^Date' /var/lib/apt/lists/192.168.56.10*_InRelease | sed 's/^/  /'
sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > ~/p1/fu.log 2>&1; echo "  full-upgrade rc=$?"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q xdotool x11-utils python3-xlib > ~/p1/inst.log 2>&1; echo "  install rc=$?"
dpkg-query -W unity compiz-core libnux-4.0-0 cinnamon-session unity-settings-daemon light-locker xdotool python3-xlib bpftrace | sed 's/^/  /'
dpkg -V unity; echo "  dpkg -V unity rc=$?"
