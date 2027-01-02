#!/bin/bash
# after.sh - guest: after a drop on the launcher the Dash stays open; it is closed by a click on a program (double click), is that still clean; then a reload of the shell and a drag
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
S=com.canonical.Unity.Launcher; B="$(gsettings get $S favorites)"; L=~/rows/log/after.txt; : > $L
python3 ~/rows/button.py $L > /dev/null 2>&1 9>&- & BP=$!; sleep 2.5; W=$(xdotool search --name '^row button$' | tail -1)
drag() { for i in $(seq 1 15); do xdotool mousemove $((246 + (32 - 246) * i / 15)) $((418 + ($1 - 418) * i / 15)); sleep 0.025; done; for i in 1 2 3 4; do xdotool mousemove 32 $(($1 + i % 2)); sleep 0.12; done; }
for k in 1 2 3 4 5 6; do
  xdotool windowactivate --sync $W; n=$(grep -c PRESS $L); bash ~/rows/open.sh xterm > /dev/null; xdotool mousemove 246 418; sleep 0.5; xdotool mousedown 1; sleep 0.25
  [ $((k % 2)) = 1 ] && { drag 228; h="dropped on the launcher"; } || { drag 767; h="dropped on the trash, refused"; }; xdotool mouseup 1; sleep 1.2; p=$(gsettings get $S favorites | grep -c uxterm)
  xdotool mousemove 137 418; sleep 0.3; xdotool click --delay 0 1 sleep 0.2 click --delay 0 1; sleep 2.5
  echo "$h (UXTerm pinned $p), then a double click on XTerm: below $(($(grep -c PRESS $L) - n)), xterm $(pidof xterm | wc -w)"
  for q in $(pidof xterm); do kill $q; done; xdotool key Escape; sleep 0.3; gsettings set $S favorites "$B"; sleep 1.2
done; kill $BP; bash ~/rows/alive.sh
