#!/bin/bash
# sufficiency.sh - UNITY-20261214-003 on target2 (as mike over ssh): is the missing environment the whole cause? Gives
# indicator-session.service the three variables the session process has (XDG_SEAT, XDG_SEAT_PATH, XDG_SESSION_ID) with a
# temporary runtime drop-in, restarts it, prints the exported actions, then locks with Unity (light-locker must be gone
# already) and clicks "Switch Account" on the lock screen's session menu with xdotool. Prints the VT, the LightDM and
# logind sessions and the journal. Argument "clean" removes the drop-in and restarts the service.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=$XDG_RUNTIME_DIR/systemd/user/indicator-session.service.d
if [ "${1:-}" = clean ]; then
  rm -f "$D/90-t003-seat-env.conf"; systemctl --user daemon-reload; systemctl --user restart indicator-session.service
  echo "cleaned; env of the service: $(tr '\0' '\n' < /proc/$(systemctl --user show -p MainPID --value indicator-session)/environ | grep -c '^XDG_SEAT')"; exit 0
fi
echo "== sufficiency $(date -u +%FT%TZ) boot $(uptime -s)"
printf '%s\n' '[Service]' 'Environment=XDG_SEAT=seat0 XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 XDG_SESSION_ID=6' > "$D/90-t003-seat-env.conf"
systemctl --user daemon-reload; systemctl --user restart indicator-session.service; sleep 3
p=$(systemctl --user show -p MainPID --value indicator-session)
echo "  service pid $p: $(tr '\0' '\n' < /proc/$p/environ | grep -E '^XDG_(SEAT|SEAT_PATH|SESSION_ID)=' | tr '\n' ' ')"
gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.DescribeAll | grep -oE "'switch-to-(greeter|user)': \([^)]*\)" | sed 's/^/  /'
pgrep -u mike -x light-locker && { echo "  light-locker is running, stop"; exit 1; }
loginctl lock-session 6; sleep 5; echo "  locked: $(loginctl show-session 6 -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"
DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool mousemove 1252 14 click 1; sleep 2
T0=$(date -u +%FT%TZ); echo "  click Switch Account at $T0"
DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool mousemove 1169 47 click 1; sleep 6
echo "  VT $(cat /sys/class/tty/tty0/active)"; loginctl list-sessions --no-legend | sed 's/^/  /'
sudo journalctl -b --since "$T0" --no-pager | grep -iE 'indicator-sessi|lightdm|greeter' | head -8 | sed 's/^/  /'
