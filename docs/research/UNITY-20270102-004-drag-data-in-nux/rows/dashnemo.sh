#!/bin/bash
# dashnemo.sh - guest: the Dash as source: a file found in the Dash (rowtext) is dropped into an open folder of Nemo; twice; and a program (XTerm) let go over the desktop
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
L=~/rows/log/dn; mkdir -p $L ~/rows/dropdir; rm -f ~/rows/dropdir/rowtext.txt; n0=$(ls ~/Рабочий\ стол | wc -l)
echo "$(date -u +%FT%TZ) libnux $(dpkg-query -W -f '${Version}' libnux-4.0-0), graphics $(md5sum /usr/lib/x86_64-linux-gnu/libnux-graphics-4.0.so.0 | cut -c1-8)"
systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY nemo ~/rows/dropdir 9>&-; sleep 4; w=$(xdotool search --onlyvisible --name '^dropdir' | tail -1); xdotool windowsize $w 540 420; xdotool windowmove $w 700 200; sleep 1
way() { for i in $(seq 1 25); do xdotool mousemove $(($1 + ($3 - $1) * i / 25)) $(($2 + ($4 - $2) * i / 25)); sleep 0.03; done; for i in 1 2 3 4 5 6; do xdotool mousemove $(($3 + i % 2)) $4; sleep 0.15; done; }
for k in 1 2; do rm -f ~/rows/dropdir/rowtext.txt; xdotool key super; sleep 2; xdotool type rowtext; sleep 3; [ $k = 1 ] && gnome-screenshot -f $L/dash.png 2>/dev/null
  xdotool mousemove 137 ${Y:-222}; sleep 0.5; xdotool mousedown 1; sleep 0.25; way 137 ${Y:-222} 1000 480; gnome-screenshot -f $L/over-$k.png 2>/dev/null; xdotool mouseup 1; sleep 3; echo "try $k: in the folder: $(ls ~/rows/dropdir | tr '\n' ' ')| on the desktop still: $(ls ~/Рабочий\ стол | grep -c rowtext)"; gnome-screenshot -f $L/after-$k.png 2>/dev/null; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 1; done
xdotool windowclose $w; bash ~/rows/alive.sh; echo "desktop files $n0, now $(ls ~/Рабочий\ стол | wc -l)"
