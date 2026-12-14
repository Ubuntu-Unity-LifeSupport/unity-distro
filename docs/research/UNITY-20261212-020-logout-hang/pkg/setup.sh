#!/bin/bash
# setup.sh - UNITY-20261212-020 package tests, on target2 from Clean-2 (as mike over ssh): the live archive, the live
# stack the reproduction ran on (unity +unity19, unity-session, cinnamon-session +unity12, lightdm +unity2,
# libgtk-nocsd0 +unity7), then the built unity-session 49.4+unity5 from ~/p1, bpftrace; prints the versions and the
# installed drop-in.
set -u
echo "== setup $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
sudo install -D -m644 ~/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
  'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
sudo apt-get update -q > ~/p1/upd.log 2>&1; echo "  update rc=$?"
sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q unity unity-session cinnamon-session lightdm libgtk-nocsd0 light-locker unity-settings-daemon bpftrace > ~/p1/inst.log 2>&1; echo "  install live stack rc=$?"
sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q ~/p1/unity-session_49.4+unity5_all.deb > ~/p1/inst2.log 2>&1; echo "  install unity5 rc=$?"
dpkg-query -W -f='${Package} ${Version}\n' | grep -E '\+unity[0-9]+' | sed 's/^/  /'
dpkg-query -W ibus bpftrace | sed 's/^/  /'
echo "  drop-in: $(dpkg -S /usr/lib/systemd/user/unity7.service.d/50-unity-session-no-restart-on-x-loss.conf)"
grep -v '^#' /usr/lib/systemd/user/unity7.service.d/50-unity-session-no-restart-on-x-loss.conf | sed 's/^/    /'
ls /etc/systemd/user/unity7.service.d 2>&1 | sed 's/^/  \/etc drop-ins: /'
sudo mkdir -p /var/log/t020
