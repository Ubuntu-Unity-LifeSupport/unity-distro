#!/bin/bash
# place.sh show WORD | save | restore | two - guest: where do programs started by hand come, when a pin stands below the running ones
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
S=com.canonical.Unity.Launcher; L=~/rows/log; mkdir -p $L
case $1 in
  show) echo "$(date -u +%T) $2: unity $(dpkg-query -W -f '${Version}' unity | sed 's/.*+//'), shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), compiz for $(ps -o etimes= -p $(pidof compiz) | tr -d ' ') s"; gsettings get $S favorites | tr -d "[]'" | tr ',' '\n' | sed 's/^ *//; s,application://,,' | tr '\n' ' '; echo;;
  save) gsettings get $S favorites > $L/place-saved.txt; wc -c < $L/place-saved.txt;;
  two) bash ~/rows/open.sh xterm > /dev/null; xdotool key Return; sleep 3; bash ~/rows/open.sh "MATE Calculator" > /dev/null; xdotool key Return; sleep 4; echo "xterm $(pidof xterm | wc -w), mate-calc $(pidof mate-calc | wc -w)";;
  restore) gsettings set $S favorites "$(cat $L/place-saved.txt)"; sleep 1; gsettings get $S favorites | diff - $L/place-saved.txt && echo "favourites as before";;
esac
