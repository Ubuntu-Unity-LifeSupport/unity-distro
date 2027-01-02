#!/bin/bash
# film.sh - guest: two unpinned programs run; XTerm is dragged from the Dash along the launcher and dropped in the empty space; a picture at each step. Leaves it pinned
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
L=~/rows/log/film; mkdir -p $L; rm -f $L/*.png
run() { systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $1; }
shot() { python3 -c "
import gi; gi.require_version('Gdk','3.0')
from gi.repository import Gdk
Gdk.init([]); Gdk.pixbuf_get_from_window(Gdk.get_default_root_window(),0,0,300,800).savev('$L/$1.png','png',[],[])"; }
for p in mate-calc pluma; do pidof $p > /dev/null || { run $p; sleep 4; }; done
xdotool mousemove 800 600; bash ~/rows/open.sh xterm > /dev/null; shot 1; px=137; py=418; xdotool mousemove $px $py; sleep 0.5; xdotool mousedown 1; sleep 0.3
n=2; for t in "90 330" "32 228" "32 320" "32 480" "32 650"; do set -- $t; for i in $(seq 1 20); do xdotool mousemove $((px + ($1 - px) * i / 20)) $((py + ($2 - py) * i / 20)); sleep 0.03; done; px=$1; py=$2; for i in 1 2 3 4 5; do xdotool mousemove $px $((py + i % 2)); sleep 0.15; done; shot $n; n=$((n + 1)); done
xdotool mouseup 1; sleep 2; shot $n; xdotool key Escape; sleep 0.5; xdotool key Escape; bash ~/rows/place.sh show dropped
