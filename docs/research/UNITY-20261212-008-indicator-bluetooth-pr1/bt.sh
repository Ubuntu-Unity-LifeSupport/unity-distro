#!/bin/bash
# bt.sh STEP - UNITY-20261212-008 on target2 (as mike over ssh). target2 has no Bluetooth adapter, so a mock BlueZ
# (python3-dbusmock 0.38.1, bluez5 template) owns org.bluez on the system bus in place of bluetoothd (DC round 1:
# accepted, with conditions). Every output goes to ~/bt (survives a poweroff).
#   setup        live archive + full-upgrade (the published indicator-bluetooth), python3-dbusmock; ~/.dirty
#   install DEB...   dpkg -i of the given indicator-bluetooth deb(s); then a cold cycle is needed (builder)
#   mock         start the mock BlueZ (root, system bus) with adapter hci0
#   devices N    add N unpaired scan devices and 3 listed ones: paired, trusted-only, connected-only
#   counts TAG   the indicator's exported action count and its system-bus match rules, RSS, MemAvailable
#   churn SECONDS RATE N RSS_LIMIT_KB MIN_AVAIL_KB
#                counts before; churn.py (as root) with monitors on the session bus (org.gtk.Menus.Changed,
#                org.gtk.Actions.Changed from indicator-bluetooth-service) and the system bus (Device1
#                PropertiesChanged and InterfacesAdded/Removed from the mock); counts after
#   menu         the device menu's labels and the root action's state
#   listed       DC condition 4: each step changes one listed or scan device, then prints the Changed counts, the
#                labels and the root state
#   state        versions, processes, RSS, MemAvailable
set -u
B=~/bt; P=~/p1; mkdir -p $B
OBJ=/com/canonical/indicator/bluetooth
env_session() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
}
pid_of() { pidof "$1" | awk '{print $1}'; }
rss() { local p; p=$(pid_of "$1"); [ -n "$p" ] && awk -v n="$1" -v p="$p" '/^VmRSS/{print "  "n" "p" RSS "$2" kB"}' /proc/$p/status || echo "  $1 not running"; }
avail() { awk '/^MemAvailable/{print "  MemAvailable "$2" kB"}' /proc/meminfo; }
sysmock() { sudo gdbus call --system -d org.bluez -o "$1" -m "$2" "${@:3}"; }
uname_for_pid() {   # $1 session|system, $2 pid: the unique bus name of that process
  local n
  for n in $(gdbus call --$1 -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.ListNames | grep -oE "':1\.[0-9]+'" | tr -d "'"); do
    [ "$(gdbus call --$1 -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID "$n" 2>/dev/null | grep -oE '[0-9]+' | head -1)" = "$2" ] && { echo "$n"; return; }
  done
}
counts() {
  env_session; local ip sn yn
  ip=$(pid_of indicator-bluetooth-service); sn=$(uname_for_pid session "$ip"); yn=$(uname_for_pid system "$ip")
  echo "  -- counts $1 at $(date -u +%T)Z: indicator-bluetooth-service $ip, session $sn, system $yn"
  echo "  actions exported: $(gdbus call --session -d "$sn" -o $OBJ -m org.gtk.Actions.List 2>&1 | grep -oE "'[^']+'" | wc -l)"
  echo "  system-bus match rules: $(sudo gdbus call --system -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.Debug.Stats.GetConnectionStats "$yn" 2>&1 | grep -oE "'MatchRules': <uint32 [0-9]+>" | grep -oE '[0-9]+$')"
  rss indicator-bluetooth-service; rss unity-panel-service; avail
}
labels() {
  env_session; local sn; sn=$(uname_for_pid session "$(pid_of indicator-bluetooth-service)")
  echo "  labels: $(gdbus call --session -d "$sn" -o $OBJ/desktop -m org.gtk.Menus.Start "[0,1,2,3,4,5,6,7,8,9,10,11,12]" 2>&1 | grep -oE "'label': <'[^']*'>" | sed -E "s/'label': <'([^']*)'>/\1/" | tr '\n' '|')"
  echo "  root: $(gdbus call --session -d "$sn" -o $OBJ -m org.gtk.Actions.Describe root-desktop 2>&1 | grep -oE "'icon': <[^>]*>|'title': <'[^']*'>|'accessible-desc': <'[^']*'>" | tr '\n' ' ')"
}
case $1 in
setup)
  echo "== setup at $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -m644 $P/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  sudo install -m644 $P/unity-distro.sources /etc/apt/sources.list.d/unity-distro.sources
  sudo apt-get update -q > $B/upd.log 2>&1; echo "  update rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > $B/fu.log 2>&1; echo "  full-upgrade rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q python3-dbusmock > $B/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W indicator-bluetooth python3-dbusmock unity cinnamon-session bluez 2>&1 | sed 's/^/  /' ;;
install)
  shift; sha256sum "$@" | sed 's/^/  /'
  sudo dpkg -i "$@" > $B/dpkg.log 2>&1; echo "  dpkg -i rc=$?"; dpkg-query -W indicator-bluetooth | sed 's/^/  /'
  dpkg -V indicator-bluetooth; echo "  dpkg -V rc=$?" ;;
mock)
  sudo systemctl stop bluetooth.service 2>/dev/null
  sudo nohup python3 -m dbusmock --system -t bluez5 > $B/mock.log 2>&1 < /dev/null &
  for i in $(seq 20); do gdbus introspect --system -d org.bluez -o /org/bluez > /dev/null 2>&1 && break; sleep 0.5; done
  sysmock /org/bluez org.bluez.Mock.AddAdapter hci0 target2 | sed 's/^/  AddAdapter: /'
  echo "  org.bluez owner: $(gdbus call --system -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.bluez); mock pid $(pgrep -u root -x python3 | tr '\n' ' ')" ;;
devices)
  n=${2:-60}
  for i in $(seq 1 $n); do sysmock /org/bluez org.bluez.Mock.AddDevice hci0 "$(printf 'AA:BB:CC:00:%02X:%02X' $((i/256)) $((i%256)))" "scan-$i" > /dev/null; done
  sysmock /org/bluez org.bluez.Mock.AddDevice hci0 11:22:33:44:55:01 "Paired headset" > /dev/null
  sysmock /org/bluez org.bluez.Mock.PairDevice hci0 11:22:33:44:55:01 > /dev/null
  sysmock /org/bluez org.bluez.Mock.AddDevice hci0 11:22:33:44:55:02 "Trusted speaker" > /dev/null
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_02 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Trusted': <true>}" > /dev/null
  sysmock /org/bluez org.bluez.Mock.AddDevice hci0 11:22:33:44:55:03 "Connected mouse" > /dev/null
  sysmock /org/bluez/hci0/dev_11_22_33_44_55_03 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Connected': <true>}" > /dev/null
  echo "  [$(date -u +%T)Z] added $n unpaired scan devices, 1 paired, 1 trusted-only, 1 connected-only" ;;
counts) counts "${2:-now}" ;;
churn)
  secs=$2; rate=$3; n=$4; rlim=$5; amin=$6; env_session
  ip=$(pid_of indicator-bluetooth-service); sn=$(uname_for_pid session "$ip"); mo=$(gdbus call --system -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.bluez | grep -oE ':1\.[0-9]+')
  echo "== churn at $(date -u +%FT%TZ), boot $(uptime -s): $secs s, $rate updates/s over $n scan devices, limits RSS $rlim kB / MemAvailable $amin kB; indicator $(dpkg-query -W -f='${Version}' indicator-bluetooth)"
  counts before
  nohup dbus-monitor --session "type='signal',sender='$sn',interface='org.gtk.Menus',member='Changed'" "type='signal',sender='$sn',interface='org.gtk.Actions',member='Changed'" > $B/session-signals.txt 2>&1 < /dev/null & m1=$!
  sudo nohup dbus-monitor --system "type='signal',sender='$mo',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'" "type='signal',sender='$mo',interface='org.freedesktop.DBus.ObjectManager'" > $B/system-signals.txt 2>&1 < /dev/null &
  sleep 2
  sudo python3 $P/churn.py "$secs" "$rate" "$n" "$rlim" "$amin"
  sleep 3; kill $m1; for p in $(pgrep -u root -x dbus-monitor); do sudo kill "$p"; done; sleep 1
  echo "  session bus, from indicator-bluetooth-service: org.gtk.Menus.Changed $(grep -c 'interface=org.gtk.Menus; member=Changed' $B/session-signals.txt), org.gtk.Actions.Changed $(grep -c 'interface=org.gtk.Actions; member=Changed' $B/session-signals.txt)"
  echo "  system bus, from the mock: PropertiesChanged $(grep -c 'member=PropertiesChanged' $B/system-signals.txt), InterfacesAdded $(grep -c 'member=InterfacesAdded' $B/system-signals.txt), InterfacesRemoved $(grep -c 'member=InterfacesRemoved' $B/system-signals.txt)"
  counts after ;;
menu) labels ;;
listed)
  env_session; ip=$(pid_of indicator-bluetooth-service); sn=$(uname_for_pid session "$ip")
  echo "== listed at $(date -u +%FT%TZ): indicator $(dpkg-query -W -f='${Version}' indicator-bluetooth)"; labels
  nohup dbus-monitor --session "type='signal',sender='$sn',interface='org.gtk.Menus',member='Changed'" "type='signal',sender='$sn',interface='org.gtk.Actions',member='Changed'" > $B/listed-signals.txt 2>&1 < /dev/null & m1=$!
  sleep 1; prev=0
  step() {
    echo "-- $1"; sleep 1.5
    local now; now=$(grep -cE 'member=Changed' $B/listed-signals.txt); echo "  Changed signals since the previous step: $((now - prev))"; prev=$now; labels
  }
  D=/org/bluez/hci0/dev_11_22_33_44_55
  sysmock ${D}_01 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Alias': <'Paired headset (renamed)'>}" > /dev/null; step "1 Alias rename of the paired device"
  sysmock ${D}_01 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'RSSI': <int16 -55>}" > /dev/null; step "2 RSSI on the paired device"
  sysmock ${D}_01 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Alias': <'Paired headset (renamed)'>}" > /dev/null; step "3 Alias set to its current value"
  sysmock /org/bluez org.bluez.Mock.PairDevice hci0 AA:BB:CC:00:00:05 > /dev/null; step "4 PairDevice of scan-5 (Paired true, UUIDs with OPP)"
  sysmock ${D}_02 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'UUIDs': <['00001105-0000-1000-8000-00805f9b34fb']>}" > /dev/null; step "5 UUIDs of the trusted speaker gain OPP"
  sysmock ${D}_03 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Connected': <false>}" > /dev/null; step "6a the connected-only mouse disconnects"
  sysmock ${D}_03 org.freedesktop.DBus.Mock.UpdateProperties org.bluez.Device1 "{'Connected': <true>}" > /dev/null; step "6b it connects again"
  sysmock /org/bluez/hci0 org.bluez.Adapter1.RemoveDevice "${D}_03" > /dev/null; step "7 RemoveDevice of the connected mouse"
  mp=$(pgrep -u root -x python3 | head -1); sudo kill "$mp"; step "8a mock stopped (pid $mp)"
  sudo nohup python3 -m dbusmock --system -t bluez5 > $B/mock2.log 2>&1 < /dev/null &
  for i in $(seq 20); do gdbus introspect --system -d org.bluez -o /org/bluez > /dev/null 2>&1 && break; sleep 0.5; done
  sysmock /org/bluez org.bluez.Mock.AddAdapter hci0 target2 > /dev/null
  for i in 1 2 3 4; do sysmock /org/bluez org.bluez.Mock.AddDevice hci0 "AA:BB:CC:00:00:0$i" "scan-$i" > /dev/null; done
  sysmock /org/bluez org.bluez.Mock.AddDevice hci0 11:22:33:44:55:01 "Paired headset" > /dev/null
  sysmock /org/bluez org.bluez.Mock.PairDevice hci0 11:22:33:44:55:01 > /dev/null
  step "8b mock restarted with 4 scan devices and the paired headset"
  kill $m1 ;;
state)
  echo "== state at $(date -u +%FT%TZ), boot $(uptime -s)"; dpkg-query -W indicator-bluetooth | sed 's/^/  /'
  rss indicator-bluetooth-service; rss unity-panel-service; avail ;;
esac
