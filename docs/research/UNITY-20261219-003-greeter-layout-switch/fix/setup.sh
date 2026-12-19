#!/bin/bash
# setup.sh - UNITY-20261219-003 on target2 from Clean-2 (as mike over ssh): the live archive and the live Unity stack
# (unity, unity-session, cinnamon-session, lightdm, libgtk-nocsd0, light-locker, unity-settings-daemon from the live archive,
# ibus from resolute-updates as in the earlier tasks, and xdotool and xterm for launching
# applications as a user would. Prints the versions.
set -u
echo "== setup $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
sudo install -D -m644 ~/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
  'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
sudo apt-get update -q > ~/p1/upd.log 2>&1; echo "  update rc=$?"
sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q unity unity-session cinnamon-session lightdm libgtk-nocsd0 light-locker unity-settings-daemon indicator-session unity-greeter xdotool xterm bpftrace notify-osd libnotify-bin > ~/p1/inst.log 2>&1; echo "  install rc=$?"
P=$(dpkg-query -W -f='${binary:Package} ${source:Package}\n' | awk '$2=="ibus"{print $1}' | tr '\n' ' ')
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q --only-upgrade $P > ~/p1/inst2.log 2>&1; echo "  ibus upgrade rc=$?"
dpkg-query -W -f='${Package} ${Version}\n' | grep -E '\+unity[0-9]+' | sed 's/^/  /'
dpkg-query -W ibus im-config bpftrace xdotool xterm bpftrace notify-osd libnotify-bin systemd libglib2.0-0t64 | sed 's/^/  /'
sudo mkdir -p /var/log/t003
