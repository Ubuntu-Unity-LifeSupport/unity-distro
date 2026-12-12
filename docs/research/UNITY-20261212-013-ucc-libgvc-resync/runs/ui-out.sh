#!/bin/bash
# UNITY-20261212-013 manual UI check, Output tab: click each output row, then the slider maxima
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0
U=${U:-ucc-ui-check}; T0=${T0:-$(date "+%F %T")}
sess () { S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}'); echo "seat0 session: $(loginctl show-session $S -p Active -p LockedHint | tr '\n' ' ')"; }
jlog () { echo "== panel journal, priority warning and above (journalctl -p warning):"; journalctl --user -u $U --since "$T0" -o cat -p warning | sort | uniq -c; echo "== panel journal, all lines:"; journalctl --user -u $U --since "$T0" -o cat | sort | uniq -c; }
st () { S=$(pactl get-default-sink); P=$(pactl list sinks | awk -v s="$S" '$1=="Name:"{n=$2} n==s && /Active Port:/{print $3}'); V=$(pactl get-sink-volume "$S" | head -1 | grep -o "[0-9]*%" | head -1); echo "   default sink=$S port=$P volume=$V panel=$(systemctl --user show $U -p SubState --value)"; }
shot () { gnome-screenshot -f /tmp/ui-$1.png 2>/dev/null; }
click () { echo "-- $1: click $2,$3"; xdotool mousemove $2 $3 click 1; sleep 2; st; shot $4; }
date -u; sess; dpkg-query -W unity-control-center; echo "panel started with G_DEBUG=fatal-criticals: a CRITICAL ends it"
systemd-run --user --unit=$U -E DISPLAY=:0 -E LC_ALL=C -E G_DEBUG=fatal-criticals unity-control-center sound >/dev/null 2>&1; sleep 4; st
click "row TestNull" 330 530 out-null
click "row Analog output / Amplifier" 415 453 out-amp
click "row Analog output / No amplifier" 415 495 out-noamp
click "row TestNull again" 330 530 out-null2
click "row Analog output / No amplifier again" 415 495 out-noamp2
echo "-- output slider: click knob, End"; xdotool mousemove 827 299 click 1; sleep 1; xdotool key End; sleep 2; st; shot slider-norm
echo "-- Allow louder than 100%: click, then slider End"; xdotool mousemove 631 333 click 1; sleep 1; xdotool mousemove 700 299 click 1; sleep 1; xdotool key End; sleep 2; st; shot slider-amp
echo "-- Allow louder off"; xdotool mousemove 631 333 click 1; sleep 2; st; shot slider-amp-off
echo "-- output slider: Home"; xdotool mousemove 700 299 click 1; sleep 1; xdotool key Home; sleep 2; st
pactl set-sink-volume @DEFAULT_SINK@ 75%; pactl set-sink-mute @DEFAULT_SINK@ 0; sleep 1; st
jlog
