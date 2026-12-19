#!/bin/bash
# lockswitch.sh RUN [ITEM] - UNITY-20261214-003 on target2 (as mike over ssh): one run of DESIGN tests 1/2. Ends
# light-locker if it runs (SIGTERM, so Unity locks itself), locks mike's seat0 session with loginctl, opens the session
# menu of Unity's lock screen panel and clicks ITEM: "switch" (Switch Account, first item, default) or "testtwo" (the
# second item, Test Two: the lock screen menu lists no current user). Then prints the VT, the sessions and indicator-session's warnings. The unlock is done from
# the greeter by the caller (password typed through the VM console).
set -u
R=${1:?run}; ITEM=${2:-switch}
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
X() { DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool "$@"; }
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}')
p=$(pgrep -u mike -x light-locker) && { kill -TERM $p; sleep 3; }
echo "== lockswitch $R $ITEM $(date -u +%FT%TZ); session $S; light-locker $(pgrep -u mike -x light-locker || echo none); org.gnome.ScreenSaver owner pid $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID org.gnome.ScreenSaver | grep -o '[0-9]*' | tail -1)"
loginctl lock-session $S; sleep 5
echo "  locked: $(loginctl show-session $S -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"
X mousemove 1252 14 click 1; sleep 2
T0=$(date -u +%FT%TZ); t0=$(date +%s.%N)
case $ITEM in switch) X mousemove 1169 47 click 1 ;; testtwo) X mousemove 1140 73 click 1 ;; esac
for i in $(seq 1 50); do [ "$(cat /sys/class/tty/tty0/active)" != tty7 ] && break; sleep 0.2; done
echo "  click at $T0; VT $(cat /sys/class/tty/tty0/active) after $(echo "$(date +%s.%N) - $t0" | bc | cut -c1-4) s"
sleep 3
loginctl list-sessions --no-legend | sed 's/^/  /'
echo "  indicator-session warnings since the click: $(sudo journalctl -b --since "$T0" --no-pager | grep -ciE 'indicator-sessi.*(assert|warn|crit)')"
