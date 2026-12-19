#!/bin/bash
# notify.sh RUN URGENCY [LOCKED] - UNITY-20261214-004 on target2 (as mike over ssh): one notification run.
# LOCKED yes (default): lock mike's seat0 session with loginctl (light-locker not running, so Unity locks and owns
# org.gnome.ScreenSaver), wait 5 s, send a notification with notify-send at URGENCY (low|normal|critical), wait 3 s,
# unlock through logind, and 1 s and 6 s later count notify-osd's visible windows. LOCKED no: the same without the lock
# (control). Records org.gnome.ScreenSaver's owner and GetActive at the send, and dbus-monitor traffic of
# org.freedesktop.Notifications and of notify-osd's GetActive calls during the run (~/p1/RUN-dbus.txt).
set -u
R=${1:?run}; U=${2:?urgency}; LOCKED=${3:-yes}
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
vis() { local p n=0; p=$(pgrep -u mike -x notify-osd) || { echo "no-notify-osd"; return; }
  for w in $(xdotool search --onlyvisible --pid $p 2>/dev/null); do n=$((n+1)); done; echo $n; }
ssowner() { gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID org.gnome.ScreenSaver 2>/dev/null | grep -o '[0-9]\+' | tail -1; }
dbus-monitor --session --monitor "interface='org.freedesktop.Notifications'" "interface='org.gnome.ScreenSaver',member='GetActive'" "type='method_return'" 2>&1 \
  | while IFS= read -r l; do printf '%s %s\n' "$(date -u +%T.%N | cut -c1-12)" "$l"; done > /home/mike/p1/$R-dbus.txt &
sleep 1
o=$(ssowner)
echo "== notify $R urgency $U locked $LOCKED $(date -u +%FT%TZ) boot $(uptime -s); session $S; notify-osd $(dpkg-query -W -f='${Version}' notify-osd) pid $(pgrep -u mike -x notify-osd || echo none); org.gnome.ScreenSaver owner pid $o ($(ps -o comm= -p ${o:-1}))"
[ "$LOCKED" = yes ] && { loginctl lock-session $S; sleep 5; }
echo "  before send: LockedHint $(loginctl show-session $S -p LockedHint --value), GetActive $(gdbus call --session -d org.gnome.ScreenSaver -o /org/gnome/ScreenSaver -m org.gnome.ScreenSaver.GetActive 2>&1), notify-osd visible windows $(vis)"
ts=$(date -u +%T.%N | cut -c1-12); notify-send -u $U "t004 $R" "sent at $ts, urgency $U"; echo "  sent at $ts"
sleep 1; echo "  1 s after send: visible $(vis)"
sleep 2
[ "$LOCKED" = yes ] && { loginctl unlock-session $S; echo "  unlocked at $(date -u +%T.%N | cut -c1-12)"; }
sleep 1; echo "  1 s after unlock/at 4 s: visible $(vis), LockedHint $(loginctl show-session $S -p LockedHint --value)"
sleep 5; echo "  6 s after unlock/at 9 s: visible $(vis)"
sleep 1; pkill -u mike -x dbus-monitor
echo "  Notify calls: $(grep -c 'member=Notify$' /home/mike/p1/$R-dbus.txt), GetActive calls: $(grep -c 'member=GetActive' /home/mike/p1/$R-dbus.txt), NotificationClosed: $(grep -c 'member=NotificationClosed' /home/mike/p1/$R-dbus.txt)"
grep -A2 'member=NotificationClosed' /home/mike/p1/$R-dbus.txt | sed 's/^/    /'
journalctl --user --since "-20s" --no-pager -o short-precise | grep -i notify | sed 's/^/  j: /'
