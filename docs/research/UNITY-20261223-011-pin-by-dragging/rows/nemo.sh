#!/bin/bash
# nemo.sh - guest: files dragged from the desktop (Nemo) to the launcher: marked, not marked, a name with a space and Cyrillic letters, a text file, two files
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED: another row runs"; exit 1; }
S=com.canonical.Unity.Launcher; L=~/rows/log/nemo; mkdir -p $L; B="$(gsettings get $S favorites)"
new() { diff <(echo "$B" | tr -d "[]' " | tr ',' '\n') <(gsettings get $S favorites | tr -d "[]'" | sed 's/, /,/g' | tr ',' '\n' | grep -vE 'ubiquity|firefox|org.gnome.Software') | grep '^>' ; }
go() { local n=$1 x=$2 y=$3 tx=$4 ty=$5; xdotool mousemove $x $y; sleep 0.4; xdotool mousedown 1; sleep 0.3
  for i in $(seq 1 25); do xdotool mousemove $((x + (tx - x) * i / 25)) $((y + (ty - y) * i / 25)); sleep 0.03; done; for i in 1 2 3 4 5 6; do xdotool mousemove $tx $((ty + i % 2)); sleep 0.2; done
  gnome-screenshot -f $L/$n.png; xdotool mouseup 1; sleep 1.5; echo "$n: new in the list: $(new | tr '\n' ' ')"; xdotool mousemove 700 600 click 1; gsettings set $S favorites "$B"; sleep 1.3; }
echo "$(date -u +%T) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"; ls ~/Рабочий\ стол
go cyrillic 152 95 32 250
go marked 152 195 32 600
go text 152 295 32 250
go text-on-writer 152 295 32 180
go unmarked 152 395 32 250
echo "$(bash ~/rows/alive.sh); crash files: $(ls /var/crash | tr '\n' ' ')"; ls ~/Рабочий\ стол
