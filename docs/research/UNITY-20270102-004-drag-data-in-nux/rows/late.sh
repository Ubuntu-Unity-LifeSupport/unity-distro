#!/bin/bash
# late.sh BUSY WAIT... - guest: EasyTAG out of the Dash into a Qt window that is BUSY seconds over its first drop; WAIT seconds later Fcitx is dragged there and held until the late answer has come, then let go
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
way() { for i in $(seq 1 12); do xdotool mousemove $(($1 + ($3 - $1) * i / 12)) $(($2 + ($4 - $2) * i / 12)); sleep 0.025; done; for i in 1 2 3; do xdotool mousemove $(($3 + i % 2)) $4; sleep 0.1; done; }
B=$1; shift; L=~/rows/log/late; mkdir -p $L; echo "$(date -u +%FT%TZ) libnux $(dpkg-query -W -f '${Version}' libnux-4.0-0) $(md5sum /usr/lib/x86_64-linux-gnu/libnux-graphics-4.0.so.0 | cut -c1-8), target busy $B s"
for w in "$@"; do LC_ALL=C.UTF-8 python3 ~/rows/qttgt.py $B 9>&- > $L/t.txt 2>&1 & Q=$!; sleep 2.5; x=$(xdotool search --name '^qttgt$' | tail -1); xdotool windowmove $x 760 250; sleep 0.5
  xdotool key super+a; sleep 3.5; xdotool mousemove 246 418; sleep 0.5; xdotool mousedown 1; sleep 0.25; way 246 418 960 420; xdotool mouseup 1; sleep $w
  [ "$AGAIN" ] && { xdotool key super+a; sleep 1.8; }; xdotool mousemove 355 418; sleep 0.1; xdotool mousedown 1; sleep 0.25; way 355 418 960 440; for i in $(seq 1 $((B * 4))); do xdotool mousemove $((960 + i % 2)) 440; sleep 0.25; done; gnome-screenshot -f $L/held-$w.png 2>/dev/null; xdotool mouseup 1; sleep 2.5
  echo "second drag $w s after the drop: $(grep -c drop $L/t.txt) drops arrived: $(cut -d: -f2- $L/t.txt | tr '\n' ' ')"; kill $Q; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 1; done; bash ~/rows/alive.sh
