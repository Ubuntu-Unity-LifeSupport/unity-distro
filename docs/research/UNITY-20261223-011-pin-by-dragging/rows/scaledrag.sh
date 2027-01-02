#!/bin/bash
# scaledrag.sh - guest: scale 2, the Dash open with xterm, the launcher is full and folded at its end. XTerm to the upper and lower half of Calc and to the last, folded icon
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
S=com.canonical.Unity.Launcher; B="$(gsettings get $S favorites)"; L=~/rows/log/more
for c in "upper 64 450" "lower 64 506" "folded 64 700"; do set -- $c; xdotool mousemove 273 424; sleep 0.5; xdotool mousedown 1; sleep 0.3
  for i in $(seq 1 25); do xdotool mousemove $((273 + ($2 - 273) * i / 25)) $((424 + ($3 - 424) * i / 25)); sleep 0.03; done; for i in $(seq 1 8); do xdotool mousemove $2 $(($3 + i % 2)); sleep 0.15; done
  gnome-screenshot -f $L/scale-$1.png 2>/dev/null; xdotool mouseup 1; sleep 1.5; echo "$1: $(gsettings get $S favorites | tr -d "[]' " | tr ',' '\n' | sed 's,application://,,' | grep -B1 xterm | tr '\n' ' ')"
  xdotool key Escape; sleep 0.3; xdotool key Escape; gsettings set $S favorites "$B"; sleep 1.5; bash ~/rows/open.sh xterm > /dev/null
done; xdotool key Escape; sleep 0.3; xdotool key Escape; bash ~/rows/alive.sh
