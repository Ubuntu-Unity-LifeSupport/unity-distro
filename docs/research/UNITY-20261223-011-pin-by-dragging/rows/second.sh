#!/bin/bash
# second.sh WAIT... - guest: EasyTAG (246,418) dropped on the launcher, WAIT s later Fcitx (355,418) is dragged there too; the Dash open on its applications page without a search, these two do not change their place
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
S=com.canonical.Unity.Launcher; L=~/rows/log/more; B="$(gsettings get $S favorites)"
new() { diff <(echo "$B" | tr ',' '\n') <(gsettings get $S favorites | tr ',' '\n') | grep '^>' | sed "s/.*application:..//; s/'.*//" | tr '\n' ' '; }
way() { for i in $(seq 1 12); do xdotool mousemove $(($1 + ($3 - $1) * i / 12)) $(($2 + ($4 - $2) * i / 12)); sleep 0.025; done; }
for w in "$@"; do
  xdotool key super+a; sleep 3.5; xdotool mousemove 246 418; sleep 0.5; xdotool mousedown 1; sleep 0.25; way 246 418 32 228; for i in 1 2; do xdotool mousemove 32 $((228 + i % 2)); sleep 0.1; done; xdotool mouseup 1; sleep $w
  xdotool mousemove 355 418; sleep 0.1; xdotool mousedown 1; sleep 0.25; way 355 418 32 330; for i in 1 2 3 4; do xdotool mousemove 32 $((330 + i % 2)); sleep 0.1; done; gnome-screenshot -f $L/second-$w.png 2>/dev/null; xdotool mouseup 1; sleep 1.5
  echo "wait $w s: pinned: $(new)"; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 0.3; gsettings set $S favorites "$B"; sleep 1.5
done; bash ~/rows/alive.sh
