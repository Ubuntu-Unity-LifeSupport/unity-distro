#!/bin/bash
# backfwd.sh - test machine, as mike (UNITY-20261223-002): the way back to the published indicator-sound and forward
# to the built one, with one bubble step after each (app_icon on the bus). Ends on the published version.
S() { echo 2020 | sudo -S -p "" "$@"; }
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=/home/mike/p1223; OLD=12.10.2+18.10.20180612-0ubuntu7+unity1; NEW=12.10.2+18.10.20180612-0ubuntu7+unity2
one() { systemctl --user restart indicator-sound.service; sleep 4; P=$(pidof indicator-sound-service)
  dbus-monitor --session "interface=org.freedesktop.Notifications,member=Notify" > $D/bf.notify 2>&1 & M=$!; sleep 0.5
  gdbus call --session --dest com.canonical.indicator.sound --object-path /com/canonical/indicator/sound --method org.gtk.Actions.Activate scroll "[<1>]" "{}" >/dev/null; sleep 1.5; kill $M
  echo "  $1: installed $(dpkg-query -W -f '${Version}' indicator-sound), pid $P, deleted mappings $(grep -E 'indicator-sound-service|libnotify' /proc/$P/maps | grep -c '(deleted)'), app_icon sent: $(grep -A3 'member=Notify' $D/bf.notify | grep string | sed -n 2p | tr -d ' ')"
  gdbus call --session --dest com.canonical.indicator.sound --object-path /com/canonical/indicator/sound --method org.gtk.Actions.Activate scroll "[<-1>]" "{}" >/dev/null; }
step() { echo "== $1"; S apt-get install -s --no-remove --allow-downgrades "$2" 2>&1 | grep -E "^Inst|^Remv|^E:"; S apt-get install -y --no-remove --allow-downgrades "$2" 2>&1 | grep -E "^E:|dpkg: (error|warning)" ; systemctl --user daemon-reload; one "$1"; }
one "start"
step "back to the published version" indicator-sound=$OLD
step "forward to the build" $D/indicator-sound_${NEW}_amd64.deb
step "back to the published version (left so)" indicator-sound=$OLD
apt-mark showhold | grep indicator-sound; apt-mark showmanual | grep -x indicator-sound; echo "  failed user units: $(systemctl --user --failed --no-legend | wc -l)"
