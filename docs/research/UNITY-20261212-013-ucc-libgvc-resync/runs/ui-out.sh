#!/bin/bash
# UNITY-20261212-013 manual UI check, Output tab: click each output row, then the slider maxima
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0
st () { S=$(pactl get-default-sink); P=$(pactl list sinks | awk -v s="$S" '$1=="Name:"{n=$2} n==s && /Active Port:/{print $3}'); V=$(pactl get-sink-volume "$S" | head -1 | grep -o "[0-9]*%" | head -1); echo "   default sink=$S port=$P volume=$V panel=$(systemctl --user show ucc-ui-check -p SubState --value)"; }
shot () { gnome-screenshot -f /tmp/ui-$1.png 2>/dev/null; }
click () { echo "-- $1: click $2,$3"; xdotool mousemove $2 $3 click 1; sleep 2; st; shot $4; }
date -u; st
click "row TestNull" 330 530 out-null
click "row Analog output / Amplifier" 415 453 out-amp
click "row Analog output / No amplifier" 415 495 out-noamp
click "row TestNull again" 330 530 out-null2
click "row Analog output / No amplifier again" 415 495 out-noamp2
echo "-- output slider: click knob, End"; xdotool mousemove 827 299 click 1; sleep 1; xdotool key End; sleep 2; st; shot slider-norm
echo "-- Allow louder than 100%: click, then slider End"; xdotool mousemove 631 333 click 1; sleep 1; xdotool mousemove 700 299 click 1; sleep 1; xdotool key End; sleep 2; st; shot slider-amp
echo "-- Allow louder off"; xdotool mousemove 631 333 click 1; sleep 2; st; shot slider-amp-off
echo "-- output slider: Home"; xdotool mousemove 700 299 click 1; sleep 1; xdotool key Home; sleep 2; st
pactl set-sink-volume @DEFAULT_SINK@ 75%; sleep 1; st
journalctl --user -u ucc-ui-check -o cat | grep -E "CRITICAL|WARNING|ERROR" | sort | uniq -c
