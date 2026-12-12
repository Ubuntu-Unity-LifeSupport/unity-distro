#!/bin/bash
# UNITY-20261212-013 manual UI check, Input tab: click input rows, input slider maximum
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0
st () { S=$(pactl get-default-source); P=$(pactl list sources | awk -v s="$S" '$1=="Name:"{n=$2} n==s && /Active Port:/{print $3}'); V=$(pactl get-source-volume "$S" | head -1 | grep -o "[0-9]*%" | head -1); echo "   default source=$S port=$P volume=$V panel=$(systemctl --user show ucc-ui-check -p SubState --value)"; }
click () { echo "-- $1: click $2,$3"; xdotool mousemove $2 $3 click 1; sleep 2; st; gnome-screenshot -f /tmp/ui-$4.png 2>/dev/null; }
date -u; echo "(the output sink was left muted by the Home step of ui-output; restored at the end)"; st
ORIG=$(pactl get-source-volume @DEFAULT_SOURCE@ | head -1 | grep -o "[0-9]*%" | head -1)
click "row Microphone / Microphone 1" 390 453 in-mic1
click "row TestNullSrc" 343 655 in-null
click "row Line in" 390 537 in-line
click "row Video (initial)" 390 621 in-video
echo "-- input slider: click knob, End"; xdotool mousemove 851 452 click 1; sleep 1; xdotool key End; sleep 2; st; gnome-screenshot -f /tmp/ui-in-max.png 2>/dev/null
pactl set-source-volume @DEFAULT_SOURCE@ $ORIG; pactl set-sink-mute @DEFAULT_SINK@ 0; sleep 1; st
echo "   sink mute: $(pactl get-sink-mute @DEFAULT_SINK@)"
journalctl --user -u ucc-ui-check -o cat | grep -E "CRITICAL|WARNING|ERROR" | sort | uniq -c
