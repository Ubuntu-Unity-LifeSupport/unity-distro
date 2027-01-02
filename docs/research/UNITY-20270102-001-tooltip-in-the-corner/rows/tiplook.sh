#!/bin/bash
# tiplook.sh - guest: XTerm above, calculator below; pointer onto the calculator, 0.1 s later XTerm closes; where is a tooltip then. Two times, and once without closing (control)
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
run() { systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $1; }
wins() { xwininfo -root -children | grep -vE ' 1x1[+]' | awk '{print $1}' | grep 0x | while read w; do xwininfo -id $w 2>/dev/null | awk -v w=$w '/Absolute upper-left X/{x=$4} /Absolute upper-left Y/{y=$4} /Width/{a=$2} /Height/{b=$2} /IsViewable/{print w,a"x"b"+"x"+"y}'; done | sort; }
for m in control close close; do
  xdotool mousemove 800 600; for k in $(pidof xterm) $(pidof mate-calc); do kill $k; done; sleep 3; run xterm; sleep 3; run mate-calc; sleep 3; wins > /tmp/w1
  P=$(pidof compiz); xdotool mousemove 30 473; sleep 0.05; xdotool mousemove 32 475; sleep 0.1; [ $m = close ] && kill $(pidof xterm); sleep 0.9; wins > /tmp/w2; gnome-screenshot -f ~/rows/log/tiplook-$m.png 2>/dev/null
  echo "$m: compiz $([ "$(pidof compiz)" = "$P" ] && echo goes on || echo ENDED); new windows: $(comm -13 /tmp/w1 /tmp/w2 | tr '\n' ';')"
done
xdotool mousemove 800 600; for k in $(pidof xterm) $(pidof mate-calc); do kill $k; done
