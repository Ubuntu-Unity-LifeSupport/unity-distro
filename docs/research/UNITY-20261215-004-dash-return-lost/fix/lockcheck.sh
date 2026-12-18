#!/bin/bash
# lockcheck.sh - UNITY-20261215-004 on target2 (as mike over ssh): a short lock smoke on the installed unity.
# 1. light-locker locks (loginctl lock-session): LockedHint, the VT (greeter on VT 8), unlock through logind + chvt 7.
# 2. light-locker stopped, Unity locks: LockedHint, VT 7, unity-lock-guard@<session> active, the lock-screen panel's
#    session menu opens (visible popup wider than 50 px of unity-panel-service-lockscreen), then Escape and unlock.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
lh() { loginctl show-session $S -p LockedHint --value; }
echo "== lockcheck $(date -u +%FT%TZ) boot $(uptime -s); unity $(dpkg-query -W -f='${Version}' unity); session $S; light-locker $(pgrep -u mike -x light-locker || echo none)"
loginctl lock-session $S; sleep 6
echo "  light-locker lock: LockedHint $(lh), VT $(cat /sys/class/tty/tty0/active)"
sleep 15
echo "  light-locker lock, 21 s after: LockedHint $(lh), VT $(cat /sys/class/tty/tty0/active)"
loginctl unlock-session $S; sudo chvt 7; sleep 4
echo "  after unlock: LockedHint $(lh), VT $(cat /sys/class/tty/tty0/active)"
p=$(pgrep -u mike -x light-locker) && { kill -TERM $p; sleep 3; }
loginctl lock-session $S; sleep 6
echo "  Unity lock: LockedHint $(lh), VT $(cat /sys/class/tty/tty0/active), unity-lock-guard@$S $(systemctl --user is-active unity-lock-guard@$S)"
P=$(systemctl --user show -p MainPID --value unity-panel-service-lockscreen)
xdotool mousemove 1252 14 click 1; sleep 2
n=0
for w in $(xdotool search --onlyvisible --pid $P 2>/dev/null); do
  [ "$(xdotool getwindowgeometry $w | awk '/Geometry/{split($2,a,"x"); print a[1]}')" -gt 50 ] && n=$((n+1))
done
echo "  lock-panel session menu popups: $n"
xdotool key Escape; sleep 1; loginctl unlock-session $S; sleep 4
echo "  after unlock: LockedHint $(lh), VT $(cat /sys/class/tty/tty0/active), guard $(systemctl --user is-active unity-lock-guard@$S)"
