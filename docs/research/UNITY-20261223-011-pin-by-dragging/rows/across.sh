#!/bin/bash
# across.sh - guest: rowtext.txt is dragged from the desktop into an open pluma window: directly (control) and with a stop over the launcher; does pluma get it
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
for k in $(pidof pluma); do kill $k; done; L=~/rows/log/more
way() { for i in $(seq 1 25); do xdotool mousemove $(($1 + ($3 - $1) * i / 25)) $(($2 + ($4 - $2) * i / 25)); sleep 0.03; done; }
for m in directly across across; do
  systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY pluma; sleep 5; w=$(xdotool search --onlyvisible --class pluma | tail -1); xdotool windowsize $w 560 420; xdotool windowmove $w 640 120; sleep 1.5
  xdotool mousemove 152 295; sleep 0.5; xdotool mousedown 1; sleep 0.3
  if [ $m = across ]; then way 152 295 32 250; for i in $(seq 1 8); do xdotool mousemove 32 $((250 + i % 2)); sleep 0.15; done; way 32 250 920 420; else way 152 295 920 420; fi
  for i in 1 2 3 4 5; do xdotool mousemove $((920 + i % 2)) 420; sleep 0.15; done; xdotool mouseup 1; sleep 2.5; gnome-screenshot -f $L/across-$m.png 2>/dev/null
  echo "$m: pluma's windows: $(for x in $(xdotool search --onlyvisible --class pluma); do xdotool getwindowname $x; done | sort -u | tr '\n' ';'); file still there: $(ls ~/Рабочий\ стол | grep -c rowtext)"; for k in $(pidof pluma); do kill $k; done; sleep 1.5
done; gsettings get com.canonical.Unity.Launcher favorites | grep -c rowtext; bash ~/rows/alive.sh
