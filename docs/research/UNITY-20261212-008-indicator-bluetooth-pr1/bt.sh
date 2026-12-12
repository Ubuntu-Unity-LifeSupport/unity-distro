#!/bin/bash
# bt.sh STEP - UNITY-20261212-008 on target2 (as mike over ssh). target2 has no Bluetooth adapter, so a mock BlueZ
# (python3-dbusmock, bluez5 template) owns org.bluez on the system bus in place of bluetoothd. Everything it sends is
# what bluetoothd sends during a scan: Device1 objects added and removed, and PropertiesChanged (RSSI) per advertisement.
# All output goes to ~/bt (survives a poweroff).
#   setup              live archive + full-upgrade (the published indicator-bluetooth), python3-dbusmock; ~/.dirty
#   mock               start the mock BlueZ (root, system bus) with adapter hci0, powered
#   devices N          add N unpaired devices (scan results) and 3 listed ones: paired, trusted-only, connected
#   churn SECONDS RATE N
#                      for SECONDS: each second, an RSSI PropertiesChanged for RATE devices from the first N unpaired
#                      ones, and every 5 s one unpaired device removed and a new one added. Counts
#                      org.gtk.Menus.Changed from indicator-bluetooth-service on the session bus, and RSS of
#                      indicator-bluetooth-service and unity-panel-service before and after.
#   menu               the indicator's exported device menu items (labels), via gdbus org.gtk.Menus.Start
#   listed             property changes of the listed devices (rename, connect/disconnect): each must update the menu
#   state              versions, processes, RSS
set -u
B=~/bt; mkdir -p $B
MOCKIF=org.bluez.Mock
env_session() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
}
rss() { local p; p=$(pgrep -x "$1" | head -1); [ -n "$p" ] && awk -v n="$1" -v p="$p" '/^VmRSS/{print n" "p" RSS "$2" kB"}' /proc/$p/status || echo "$1 not running"; }
sysmock() { sudo gdbus call --system -d org.bluez -o "$1" -m "$2" "${@:3}"; }
indpid() { pgrep -x indicator-bluet | head -1; }
indname() {   # unique bus name of indicator-bluetooth-service on the session bus
  local p n; p=$(indpid)
  for n in $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.ListNames | grep -oE "':1\.[0-9]+'" | tr -d "'"); do
    [ "$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID "$n" 2>/dev/null | grep -oE '[0-9]+')" = "$p" ] && { echo "$n"; return; }
  done
}
case $1 in
setup)
  echo "== setup at $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -m644 ~/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  sudo install -m644 ~/p1/unity-distro.sources /etc/apt/sources.list.d/unity-distro.sources
  sudo apt-get update -q > $B/upd.log 2>&1; echo "  update rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > $B/fu.log 2>&1; echo "  full-upgrade rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q python3-dbusmock > $B/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W indicator-bluetooth python3-dbusmock unity cinnamon-session bluez 2>&1 | sed 's/^/  /' ;;
mock)
  sudo systemctl stop bluetooth.service 2>/dev/null
  sudo nohup python3 -m dbusmock --system -t bluez5 > $B/mock.log 2>&1 < /dev/null &
  for i in $(seq 20); do gdbus introspect --system -d org.bluez -o /org/bluez > /dev/null 2>&1 && break; sleep 0.5; done
  sysmock /org/bluez $MOCKIF.AddAdapter hci0 target2 | sed 's/^/  AddAdapter: /'
  echo "  org.bluez owner: $(gdbus call --system -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.bluez)" ;;
devices)
  n=${2:-60}
  for i in $(seq 1 $n); do sysmock /org/bluez $MOCKIF.AddDevice hci0 "$(printf 'AA:BB:CC:00:%02X:%02X' $((i/256)) $((i%256)))" "scan-$i" > /dev/null; done
  sysmock /org/bluez $MOCKIF.AddDevice hci0 11:22:33:44:55:01 "Paired headset" > /dev/null
  sysmock /org/bluez $MOCKIF.PairDevice hci0 11:22:33:44:55:01 > /dev/null
  sysmock /org/bluez $MOCKIF.AddDevice hci0 11:22:33:44:55:02 "Trusted speaker" > /dev/null
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_02 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Trusted': <true>}" > /dev/null
  sysmock /org/bluez $MOCKIF.AddDevice hci0 11:22:33:44:55:03 "Connected mouse" > /dev/null
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_03 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Connected': <true>}" > /dev/null
  echo "  [$(date -u +%T)Z] added $n unpaired devices, 1 paired, 1 trusted-only, 1 connected" ;;
churn)
  secs=${2:-60}; rate=${3:-30}; n=${4:-60}; env_session
  nm=$(indname); echo "== churn at $(date -u +%FT%TZ): ${secs} s, $rate RSSI updates/s over the first $n unpaired devices; indicator-bluetooth-service $(indpid) bus name $nm"
  rss indicator-bluetooth-service; rss unity-panel-service
  nohup dbus-monitor --session "type='signal',sender='$nm',interface='org.gtk.Menus',member='Changed'" > $B/menus-changed.txt 2>&1 < /dev/null & mon=$!
  sleep 1; t0=$(date +%s); k=$n
  while [ $(( $(date +%s) - t0 )) -lt $secs ]; do
    for j in $(seq 1 $rate); do
      i=$(( (RANDOM % n) + 1 ))
      sysmock "/org/bluez/hci0/dev_$(printf 'AA_BB_CC_00_%02X_%02X' $((i/256)) $((i%256)))" org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'RSSI': <int16 -$((40 + RANDOM % 50))>}" > /dev/null 2>&1 &
    done
    wait
    if [ $(( ($(date +%s) - t0) % 5 )) -eq 0 ]; then
      k=$((k+1))
      sysmock /org/bluez $MOCKIF.AddDevice hci0 "$(printf 'AA:BB:CC:01:%02X:%02X' $((k/256)) $((k%256)))" "scan-new-$k" > /dev/null
      sysmock /org/bluez/hci0 org.bluez.Adapter1.RemoveDevice "/org/bluez/hci0/dev_$(printf 'AA_BB_CC_01_%02X_%02X' $(((k-1)/256)) $(((k-1)%256)))" > /dev/null 2>&1
    fi
    sleep 1
  done
  sleep 2; kill $mon
  echo "  org.gtk.Menus.Changed from indicator-bluetooth-service: $(grep -c 'member=Changed' $B/menus-changed.txt)"
  rss indicator-bluetooth-service; rss unity-panel-service ;;
menu)
  env_session; nm=$(indname)
  for p in $(gdbus introspect --session -d "$nm" -o /com/canonical/indicator/bluetooth -r -p 2>/dev/null | grep -oE '/com/canonical/indicator/bluetooth/[a-z_]+' | sort -u); do
    echo "  menu $p:"; gdbus call --session -d "$nm" -o "$p" -m org.gtk.Menus.Start "[0,1,2,3,4,5,6,7,8,9]" 2>&1 | grep -oE "'label': <'[^']*'>" | sed 's/^/    /'
  done ;;
listed)
  env_session; nm=$(indname)
  nohup dbus-monitor --session "type='signal',sender='$nm',interface='org.gtk.Menus',member='Changed'" > $B/menus-listed.txt 2>&1 < /dev/null & mon=$!
  sleep 1
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_01 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Alias': <'Paired headset (renamed)'>}" > /dev/null; sleep 1
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_03 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Connected': <false>}" > /dev/null; sleep 1
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_03 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Connected': <true>}" > /dev/null; sleep 2
  kill $mon
  echo "  org.gtk.Menus.Changed after a rename and a disconnect/connect of listed devices: $(grep -c 'member=Changed' $B/menus-listed.txt)" ;;
state)
  echo "== state at $(date -u +%FT%TZ), boot $(uptime -s)"; dpkg-query -W indicator-bluetooth | sed 's/^/  /'
  rss indicator-bluetooth-service | sed 's/^/  /'; rss unity-panel-service | sed 's/^/  /' ;;
esac
