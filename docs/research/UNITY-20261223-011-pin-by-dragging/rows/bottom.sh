#!/bin/bash
# bottom.sh - guest: launcher at the bottom, calculator and pluma run, the Dash is open with xterm. XTerm to the left and right half of Calc, and to the empty space
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
S=com.canonical.Unity.Launcher; B="$(gsettings get $S favorites)"; L=~/rows/log/more
for c in "left 196 768" "right 222 768" "empty 900 768" "trash 1248 768"; do set -- $c; xdotool mousemove 73 500; sleep 0.5; xdotool mousedown 1; sleep 0.3
  for i in $(seq 1 25); do xdotool mousemove $((73 + ($2 - 73) * i / 25)) $((500 + ($3 - 500) * i / 25)); sleep 0.03; done; for i in 1 2 3 4 5; do xdotool mousemove $(($2 + i % 2)) $3; sleep 0.15; done
  gnome-screenshot -f $L/bottom-$1.png 2>/dev/null; xdotool mouseup 1; sleep 1.5; echo "$1: $(gsettings get $S favorites | tr -d "[]' " | tr ',' '\n' | sed 's,application://,,' | grep -B1 xterm | tr '\n' ' ')"
  xdotool key Escape; sleep 0.3; xdotool key Escape; gsettings set $S favorites "$B"; sleep 1.5; bash ~/rows/open.sh xterm > /dev/null
done; xdotool key Escape; sleep 0.3; xdotool key Escape; kill $(pidof mate-calc) $(pidof pluma); gsettings set $S launcher-position Left; sleep 3; gsettings get $S launcher-position; bash ~/rows/alive.sh
