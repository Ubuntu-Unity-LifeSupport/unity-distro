#!/bin/bash
# live-check.sh - UNITY-20261017-009 on target2 from Clean-2 (as mike over ssh): install libunity-gtk4-menu0 from the
# live archive and compare it with the gated build.
set -u
echo "== live check $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
sudo install -D -m644 /home/mike/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
  'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
sudo apt-get update -q > /home/mike/p1/upd.log 2>&1; echo "  update rc=$?"
apt-cache policy libunity-gtk4-menu0 | sed 's/^/  /'
sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q libunity-gtk4-menu0 > /home/mike/p1/inst.log 2>&1; echo "  install rc=$?"
dpkg-query -W libunity-gtk4-menu0 | sed 's/^/  /'
sudo dpkg -V libunity-gtk4-menu0; echo "  dpkg -V rc=$?"
sha256sum /var/cache/apt/archives/libunity-gtk4-menu0_0.15_amd64.deb | sed 's/^/  /'
