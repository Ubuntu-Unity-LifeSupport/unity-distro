#!/bin/bash
# UNITY-20261212-013: restore the live +unity4 on target, remove the test helpers, record the result
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DEBIAN_FRONTEND=noninteractive
date -u
for m in $(pactl list short modules | awk '/module-null-(sink|source)/{print $1}'); do pactl unload-module $m; done
echo "== sinks: $(pactl list short sinks | cut -f2 | tr '\n' ' ')"; echo "== default sink: $(pactl get-default-sink), default source: $(pactl get-default-source)"
sudo apt-get update -q >/dev/null 2>&1
sudo -E apt-get purge -y -q unity-control-center-dbgsym libunity-control-center1-dbgsym xdotool libxdo3 libpulse-dev pkg-config >/dev/null 2>&1; echo "purge rc=$?"
sudo -E apt-get install -y -q --allow-downgrades unity-control-center=15.04.0+23.04.20230220-0ubuntu13+unity4 libunity-control-center1=15.04.0+23.04.20230220-0ubuntu13+unity4 >/dev/null 2>&1; echo "reinstall rc=$?"
echo "== downloaded live debs (sha256):"; sha256sum /var/cache/apt/archives/unity-control-center_*unity4*.deb /var/cache/apt/archives/libunity-control-center1_*unity4*.deb
echo "== installed: $(dpkg-query -W -f '${Package} ${Version}; ' unity-control-center libunity-control-center1)"
echo "== dpkg --verify unity-control-center libunity-control-center1: $(dpkg --verify unity-control-center libunity-control-center1 | wc -l) differences"
echo "== test packages still installed (xdotool libxdo3 libpulse-dev pkg-config, dbgsym): $(dpkg -l xdotool libxdo3 libpulse-dev pkg-config unity-control-center-dbgsym libunity-control-center1-dbgsym 2>/dev/null | grep -c ^ii)"
echo "== apt-get -s autoremove would remove: $(apt-get -s autoremove | awk '/^Remv/{print $2}' | tr '\n' ' ')"
gsettings set org.gnome.desktop.session idle-delay "uint32 300"; echo "== idle-delay: $(gsettings get org.gnome.desktop.session idle-delay)"
for d in p013 h013 pa-p013-nofatal pa-p013-fatal; do X=$HOME/$d; rm -rf -- "${X:?}"; done
rm -f ~/repro.sh ~/pa-panel-check.sh ~/paparse.py ~/ui-out.sh ~/ui-in.sh ~/ui-slider-parity.sh ~/install-check.sh /tmp/ui-*.png
sudo rm -f /var/crash/_usr_bin_unity-control-center.1000.crash
echo "== crash files for the panel: $(ls /var/crash | grep -c control-center)"
echo "== sudo apt-get check: $(sudo apt-get check >/dev/null 2>&1 && echo ok || echo FAIL)"
