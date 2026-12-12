#!/bin/bash
# UNITY-20261212-013: the same slider steps on the installed build (for comparison with live +unity4)
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0
sv () { echo "   sink volume=$(pactl get-sink-volume @DEFAULT_SINK@ | head -1 | grep -o '[0-9]*%' | head -1) $(pactl get-sink-mute @DEFAULT_SINK@) source volume=$(pactl get-source-volume @DEFAULT_SOURCE@ | head -1 | grep -o '[0-9]*%' | head -1) panel=$(systemctl --user show ucc-ui-check -p SubState --value)"; }
date -u; dpkg-query -W unity-control-center
systemd-run --user --unit=ucc-ui-check -E DISPLAY=:0 -E LC_ALL=C unity-control-center sound >/dev/null 2>&1; sleep 4
OS=$(pactl get-sink-volume @DEFAULT_SINK@ | head -1 | grep -o "[0-9]*%" | head -1); OI=$(pactl get-source-volume @DEFAULT_SOURCE@ | head -1 | grep -o "[0-9]*%" | head -1); sv
echo "-- output slider End"; xdotool mousemove 827 299 click 1; sleep 1; xdotool key End; sleep 2; sv
echo "-- Allow louder on, End"; xdotool mousemove 631 333 click 1; sleep 1; xdotool mousemove 700 299 click 1; sleep 1; xdotool key End; sleep 2; sv
echo "-- Allow louder off"; xdotool mousemove 631 333 click 1; sleep 2; sv
echo "-- Input tab, input slider End"; xdotool mousemove 382 373 click 1; sleep 2; xdotool mousemove 851 452 click 1; sleep 1; xdotool key End; sleep 2; sv
pactl set-sink-volume @DEFAULT_SINK@ $OS; pactl set-source-volume @DEFAULT_SOURCE@ $OI; pactl set-sink-mute @DEFAULT_SINK@ 0; sleep 1; sv
systemctl --user stop ucc-ui-check; journalctl --user -u ucc-ui-check -o cat --since "-2min" | grep -E "CRITICAL|WARNING|ERROR" | sort | uniq -c
