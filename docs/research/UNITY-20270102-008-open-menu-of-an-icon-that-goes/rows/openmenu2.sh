#!/bin/bash
# openmenu2.sh ROUNDS X - guest: the same with the menu of a window (calculator), its program ends while the menu is open
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
wins() { xwininfo -root -tree 2>/dev/null | grep -i "unity-panel-service" | grep -oE "0x[0-9a-f]+" | sort -u | while read w; do xwininfo -id $w 2>/dev/null | awk -v w=$w '/Width/{a=$2} /Height/{b=$2} /IsViewable/{if (a>40) print w":"a"x"b}'; done | tr '\n' ' '; }
P=$(pidof unity-panel-service); echo "$(date -u +%FT%TZ) unity-services $(dpkg-query -W -f '${Version}' unity-services), service $P"; mkdir -p ~/rows/log/om2
for k in $(seq 1 $1); do
  systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY mate-calc 9>&-; sleep 3.5; T=$(pidof mate-calc); xdotool mousemove 200 14; sleep 0.7; [ $k = 1 ] && gnome-screenshot -f ~/rows/log/om2/icon.png 2>/dev/null
  xdotool mousemove $2 15; sleep 0.3; xdotool click 1; sleep 1; a=$(wins); [ $k -le 2 ] && gnome-screenshot -f ~/rows/log/om2/open-$k.png 2>/dev/null
  kill $T; wait $T 2>/dev/null; sleep 1.2; b=$(wins); [ $k -le 2 ] && gnome-screenshot -f ~/rows/log/om2/after-$k.png 2>/dev/null; q=$(pidof unity-panel-service)
  echo "$(date -u +%T) round $k: windows with the menu open: ${a:-none} | program ended: ${b:-none} | $([ "$q" = "$P" ] && echo goes on || echo "ENDED, now $q")"; P=$q
  [ -n "$b" ] && { xdotool key Escape; sleep 0.5; echo "   after Escape: $(wins)"; }
done; xdotool mousemove 800 600
