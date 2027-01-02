#!/bin/bash
# fxlogin.sh pin|after - guest. pin: XTerm, Firefox (a snap) and two desktop files are pinned by dragging, the shell loaded again with a drag standing over it, reloads, pins counted. after (new login): same list, Firefox starts at one click, then the list as it was
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
S=com.canonical.Unity.Launcher; L=~/rows/log
esc() { xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 1; }
case $1 in
pin) bash ~/rows/place.sh save; bash ~/rows/standing.sh; echo "favourites after the drag that stood over a reload:"; gsettings get $S favorites | diff - $L/place-saved.txt && echo "as before, nothing pinned"; bash ~/rows/place.sh restore
  bash ~/rows/pdrag.sh r5 152 195 34 228 1 | head -1; bash ~/rows/open.sh firefox > /dev/null; gnome-screenshot -f $L/fx-dash.png 2>/dev/null; bash ~/rows/pdrag.sh fx 137 222 34 150 1 | head -1; esc
  bash ~/rows/pdrag.sh r6 152 95 34 228 1 | head -1; bash ~/rows/reloadpins.sh 2; bash ~/rows/place.sh show pinned; gsettings get $S favorites > $L/fx-list.txt;;
after) bash ~/rows/place.sh show "after the login"; gsettings get $S favorites | diff - $L/fx-list.txt && echo "the list is the one from before the login"; bash ~/rows/reloadpins.sh 0
  gnome-screenshot -f $L/fx-login.png 2>/dev/null; xdotool mousemove 32 180; sleep 0.6; xdotool click 1; sleep 25; echo "firefox processes: $(pgrep -c firefox)"; gnome-screenshot -f $L/fx-open.png 2>/dev/null; w=$(xdotool search --onlyvisible --class firefox | tail -1); [ -n "$w" ] && xdotool windowactivate --sync $w key ctrl+q; sleep 4; bash ~/rows/place.sh restore;;
esac; bash ~/rows/alive.sh
