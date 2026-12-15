#!/bin/bash
# live-check.sh STEP - UNITY-20261201-010 on target-desktop (as mike over ssh): the published unity +unity20.
#   install  apt update from the live archive; reinstall the unity packages from it; the candidate, the versions,
#            dpkg -V, the downloaded debs' sha256, the guard helper and its user units
#   session  after a cold start: the installed library against the package, an ordinary lock and unlock with the
#            guard unit's state while locked and after the unlock
set -u
V=7.7.1+26.04.20260306-0ubuntu3+unity20
P="unity libunity-core-6.0-9 unity-schemas unity-services unity-uwidgets"
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(cat /proc/sys/kernel/random/boot_id), $(timedatectl show -p NTPSynchronized)"
  sudo apt-get update -q 2>&1 | grep -E 'unity-distro|^Err|^W:' | sed 's/^/  /'
  apt-cache policy unity | sed -n '1,8p' | sed 's/^/  /'
  for p in $P; do sudo rm -f /var/cache/apt/archives/${p}_${V}_*.deb; done
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q --reinstall $P > /tmp/live-install.log 2>&1; echo "  apt-get install --reinstall rc=$?"
  grep -E '^(Get|Setting up)' /tmp/live-install.log | sed 's/^/  /'
  dpkg-query -W $P | sed 's/^/  /'
  for p in $P; do sudo dpkg -V $p; echo "  dpkg -V $p rc=$?"; done
  sha256sum /var/cache/apt/archives/*_${V}_*.deb | sed 's#/var/cache/apt/archives/##; s/^/  /'
  ls -l /usr/lib/x86_64-linux-gnu/unity/unity-lock-guard /usr/lib/systemd/user/unity-lock-guard@.service \
    /usr/lib/systemd/user/unity-lock-guard-fallback@.service 2>&1 | awk '{print "  "$1, $NF}'
  ;;
session)
  export DISPLAY=:0 XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
  S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}' | tail -1)
  st() { echo "  $1: hint $(loginctl show-session $S -p LockedHint --value), unity $(timeout 5 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>&1), guard $(systemctl --user is-active unity-lock-guard@$S.service)"; }
  echo "== session $(date -u +%FT%TZ), boot $(cat /proc/sys/kernel/random/boot_id), $(timedatectl show -p NTPSynchronized), session $S"
  dpkg-query -W unity | sed 's/^/  /'
  echo "  libunityshell.so $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-32), package $(grep 'compiz/libunityshell.so$' /var/lib/dpkg/info/unity.md5sums | cut -c1-32)"
  echo "  compiz $(pgrep -x compiz), light-locker [$(pgrep -x light-locker | tr '\n' ' ')]"
  pkill -x light-locker; sleep 1
  st before; loginctl lock-session $S; sleep 5; st locked
  loginctl unlock-session $S; sleep 4; st unlocked
  journalctl --user -b -o cat --no-pager -u "unity-lock-guard@$S.service" | tail -4 | sed 's/^/  /'
  ;;
esac
