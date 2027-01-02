#!/bin/bash
# qtrow.sh - guest: a file dropped on the launcher from the desktop (Nemo), then a drag from a small Qt program with ANOTHER file. Which file does the launcher take?
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
S=com.canonical.Unity.Launcher; B="$(gsettings get $S favorites)"; L=~/rows/log/qt; mkdir -p $L; K=~/Рабочий\ стол
new() { diff <(echo "$B" | tr ',' '\n') <(gsettings get $S favorites | tr ',' '\n') | grep '^>' | sed "s/^> *//" | tr '\n' ' '; }
back() { gsettings set $S favorites "$B"; sleep 1.5; }
way() { for i in $(seq 1 20); do xdotool mousemove $(($1 + ($3 - $1) * i / 20)) $(($2 + ($4 - $2) * i / 20)); sleep 0.03; done; for i in 1 2 3 4 5 6; do xdotool mousemove $(($3 + i % 2)) $4; sleep 0.15; done; }
qt() { env -u LC_ALL LC_ALL=C.UTF-8 python3 ~/rows/${SRC:-qtsrc.py} "$1" 700 300 9>&- > $L/$2.txt 2>&1 & Q=$!; sleep 2.5; w=$(xdotool search --name '^qtsrc$' | tail -1); xdotool windowmove $w 700 300; sleep 0.7; xdotool mousemove 800 380; sleep 0.3; xdotool mousedown 1; sleep 0.2; way 800 380 32 228; gnome-screenshot -f $L/$2.png 2>/dev/null; xdotool mouseup 1; sleep 3; kill $Q; echo "$2: $(grep qt $L/$2.txt) | new in the list: $(new)"; back; }
nemo() { xdotool mousemove $1 $2; sleep 0.5; xdotool mousedown 1; sleep 0.3; way $1 $2 32 228; xdotool mouseup 1; sleep 1.5; echo "   from the desktop, accepted: $(new)"; back; }
echo "$(date -u +%FT%TZ) libnux $(dpkg-query -W -f '${Version}' libnux-4.0-0), shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), $(md5sum /usr/lib/x86_64-linux-gnu/libnux-graphics-4.0.so.0 | cut -c1-8) graphics"
echo "A control, no drop before:"; qt "$K/marked.desktop" a-marked; 
echo "B drop of the Cyrillic file, then Qt with marked.desktop:"; nemo 152 95; qt "$K/marked.desktop" b-marked
echo "C drop of the Cyrillic file, then Qt with the text file:"; nemo 152 95; qt "$K/rowtext.txt" c-text
echo "D Qt again with marked.desktop, nothing in between:"; qt "$K/marked.desktop" d-marked
echo "favourites $([ "$(gsettings get $S favorites)" = "$B" ] && echo as before || echo CHANGED); $(bash ~/rows/alive.sh); $(ls /var/crash | tr '\n' ' ')"
