#!/bin/bash
# readerdrag.sh ROUNDS - guest: Orca runs; programs are pinned by dragging out of the Dash (second.sh, two drags a round), another reader starts between; then a program with an icon in the panel comes and goes. Do compiz and unity-panel-service go on
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
O=$(gsettings get org.gnome.desktop.interface toolkit-accessibility); C=$(pidof compiz); P=$(pidof unity-panel-service); n=$(ls /var/crash | wc -l)
echo "$(date -u +%FT%TZ) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), panel service $(md5sum /proc/$P/exe | cut -c1-8), compiz $C, service $P"
systemd-run --user --quiet --collect --unit roworca --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY orca --replace; sleep 8; echo "orca runs: $(pgrep -xc orca)"
for k in $(seq 1 $1); do echo "round $k: $(bash ~/rows/second.sh 1.2 2>&1 | head -1) | reader: $(timeout 15 python3 ~/rows/reader.py 2>/dev/null | cut -c1-60) | compiz $([ "$(pidof compiz)" = "$C" ] && echo goes on || echo ENDED) | service $([ "$(pidof unity-panel-service)" = "$P" ] && echo goes on || echo ENDED)"; done
bash ~/rows/trayrow.sh 4; echo "orca still runs: $(pgrep -xc orca)"; systemctl --user stop roworca; gsettings set org.gnome.desktop.interface toolkit-accessibility $O
echo "compiz $(pidof compiz), was $C; service $(pidof unity-panel-service), was $P; crash files $n before, $(ls /var/crash | wc -l) after"
