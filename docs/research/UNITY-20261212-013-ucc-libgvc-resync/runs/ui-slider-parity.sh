#!/bin/bash
# UNITY-20261212-013: the same slider steps on the installed build (for comparison with live +unity4)
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0
U=${U:-ucc-ui-check}; T0=${T0:-$(date "+%F %T")}
sess () { S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}'); echo "seat0 session: $(loginctl show-session $S -p Active -p LockedHint | tr '\n' ' ')"; }
jlog () { echo "== panel journal, priority warning and above (journalctl -p warning):"; journalctl --user -u $U --since "$T0" -o cat -p warning | sort | uniq -c; echo "== panel journal, all lines:"; journalctl --user -u $U --since "$T0" -o cat | sort | uniq -c; }
sv () { echo "   sink volume=$(pactl get-sink-volume @DEFAULT_SINK@ | head -1 | grep -o '[0-9]*%' | head -1) $(pactl get-sink-mute @DEFAULT_SINK@) source volume=$(pactl get-source-volume @DEFAULT_SOURCE@ | head -1 | grep -o '[0-9]*%' | head -1) panel=$(systemctl --user show $U -p SubState --value)"; }
date -u; sess; dpkg-query -W unity-control-center; echo "panel started with G_DEBUG=fatal-criticals: a CRITICAL ends it"
systemd-run --user --unit=$U -E DISPLAY=:0 -E LC_ALL=C -E G_DEBUG=fatal-criticals unity-control-center sound >/dev/null 2>&1; sleep 4
OS=$(pactl get-sink-volume @DEFAULT_SINK@ | head -1 | grep -o "[0-9]*%" | head -1); OI=$(pactl get-source-volume @DEFAULT_SOURCE@ | head -1 | grep -o "[0-9]*%" | head -1); sv
echo "-- output slider End"; xdotool mousemove 827 299 click 1; sleep 1; xdotool key End; sleep 2; sv
echo "-- Allow louder on, End"; xdotool mousemove 631 333 click 1; sleep 1; xdotool mousemove 700 299 click 1; sleep 1; xdotool key End; sleep 2; sv
echo "-- Allow louder off"; xdotool mousemove 631 333 click 1; sleep 2; sv
echo "-- Input tab, input slider End"; xdotool mousemove 382 373 click 1; sleep 2; xdotool mousemove 851 452 click 1; sleep 1; xdotool key End; sleep 2; sv
pactl set-sink-volume @DEFAULT_SINK@ $OS; pactl set-source-volume @DEFAULT_SOURCE@ $OI; pactl set-sink-mute @DEFAULT_SINK@ 0; sleep 1; sv
systemctl --user stop $U; jlog
