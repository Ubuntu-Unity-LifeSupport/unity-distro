#!/bin/bash
# more.sh PART... - guest: the remaining rows of pinning by dragging. Favourites are set back after each
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
S=com.canonical.Unity.Launcher; L=~/rows/log/more; mkdir -p $L; B="$(gsettings get $S favorites)"
list() { gsettings get $S favorites | tr -d "[]'" | sed 's/, /\n/g' | sed 's,application://,,' | grep -vE '^(ubiquity|firefox|org.gnome.Software)'; }
back() { xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 0.3; gsettings set $S favorites "$B"; sleep ${1:-1.3}; }
way() { local px=$1 py=$2 x=$3 y=$4; for i in $(seq 1 ${5:-20}); do xdotool mousemove $((px + (x - px) * i / ${5:-20})) $((py + (y - py) * i / ${5:-20})); sleep 0.025; done; }
pinned() { list | grep -c 'debian-xterm.desktop'; }
dash() { bash ~/rows/open.sh ${1:-xterm} > /dev/null; xdotool mousemove 137 ${2:-418}; sleep 0.5; xdotool mousedown 1; sleep 0.25; }
shot() { gnome-screenshot -f $L/$1.png 2>/dev/null; }
echo "$(date -u +%T) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
for part in "$@"; do case $part in
twenty) ok=0; for k in $(seq 1 20); do dash; way 137 418 32 228 12; xdotool mouseup 1; sleep 1; [ $(pinned) = 1 ] && ok=$((ok + 1)) || echo "  drop $k: not pinned"; back 0.8; done; echo "twenty quick drops, let go at once on arrival: pinned $ok of 20";;
second) for k in 1 2 3; do dash; way 137 418 32 228 12; xdotool mousemove 32 229; sleep 0.1; xdotool mouseup 1; sleep 0.25
    a=$(pinned); xdotool mousemove 246 418; sleep 0.15; xdotool mousedown 1; sleep 0.25; way 246 418 32 300 12; for i in 1 2 3; do xdotool mousemove 32 $((300 + i % 2)); sleep 0.1; done; xdotool mouseup 1; sleep 1.5
    echo "second drag at once, try $k: first pinned $a, second (UXTerm) pinned $(list | grep -c debian-uxterm.desktop)"; back; done;;
escape) dash; way 137 418 32 228; sleep 0.5; xdotool key Escape; sleep 1; shot escape; xdotool mouseup 1; sleep 1.5; echo "Escape over the gap, then let go: pinned $(pinned)"; back;;
escfile) xdotool mousemove 152 195; sleep 0.4; xdotool mousedown 1; sleep 0.3; way 152 195 32 228; for i in 1 2 3; do xdotool mousemove 32 $((228 + i % 2)); sleep 0.2; done; shot escfile-1; xdotool key Escape; sleep 1.2; shot escfile-2; xdotool mouseup 1; sleep 1.5; [ "$(gsettings get $S favorites)" = "$B" ] && echo "file from the desktop, Escape over the gap, then let go: nothing pinned" || echo "file, Escape: PINNED"; back;;
there) gsettings set $S favorites "$(echo "$B" | sed "s/'unity:\/\/running-apps'/'application:\/\/debian-xterm.desktop', &/")"; sleep 1.5; dash xterm ${TY:-222}; way 137 ${TY:-222} 32 130; for i in 1 2 3 4; do xdotool mousemove 32 $((130 + i % 2)); sleep 0.15; done; xdotool mouseup 1; sleep 1.5; shot there; echo "XTerm pinned last, dragged from the Dash below the files icon: times in the list $(pinned), order: $(list | tr '\n' ' ')"; back;;
below) gsettings set $S favorites "$(echo "$B" | sed "s/'application:\/\/libreoffice-calc.desktop', //; s/'unity:\/\/running-apps'/&, 'application:\/\/libreoffice-calc.desktop'/")"; sleep 1; systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY mate-calc; sleep 4; shot below-start; dash; way 137 418 32 650; for i in 1 2 3 4; do xdotool mousemove 32 $((650 + i % 2)); sleep 0.15; done; shot below; xdotool mouseup 1; sleep 1.5; echo "a pin (Calc) stands below the running ones, drop in the empty space: $(list | tr '\n' ' ')"; kill $(pidof mate-calc); back;;
office) bash ~/rows/open.sh "libreoffice draw" > /dev/null; shot office-dash; xdotool mousemove 137 ${OY:-222}; sleep 0.5; xdotool mousedown 1; sleep 0.25; way 137 ${OY:-222} 32 228; for i in 1 2 3 4; do xdotool mousemove 32 $((228 + i % 2)); sleep 0.15; done; shot office; xdotool mouseup 1; sleep 1.5; echo "LibreOffice Draw from the Dash: new: $(list | grep draw)"; back;;
two) xdotool mousemove 152 95 click 1; sleep 0.4; xdotool keydown ctrl; xdotool mousemove 152 195 click 1; xdotool keyup ctrl; sleep 0.5; xdotool mousedown 1; sleep 0.3; way 152 195 32 250; for i in 1 2 3 4; do xdotool mousemove 32 $((250 + i % 2)); sleep 0.2; done; shot two; xdotool mouseup 1; sleep 1.5; [ "$(gsettings get $S favorites)" = "$B" ] && echo "two marked files at once: nothing pinned" || echo "two marked files at once: PINNED: $(list | tr '\n' ' ')"; xdotool mousemove 800 600 click 1; back;;
esac; done
echo "$(bash ~/rows/alive.sh); crash files: $(ls /var/crash | tr '\n' ' '); favourites $([ "$(gsettings get $S favorites)" = "$B" ] && echo as before || echo CHANGED)"; ls ~/Рабочий\ стол | tr '\n' ' '; echo
