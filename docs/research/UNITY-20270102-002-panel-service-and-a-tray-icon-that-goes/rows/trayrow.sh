#!/bin/bash
# trayrow.sh ROUNDS - guest: a program with an icon in the panel starts, a reader reads the panel, the program ends, a reader starts again. Does unity-panel-service go on, how many objects does it give
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
i() { timeout 10 python3 ~/rows/items.py 2>&1 | tail -1 | cut -c1-90; }
P=$(pidof unity-panel-service); echo "$(date -u +%FT%TZ) unity-services $(dpkg-query -W -f '${Version}' unity-services), service $P, $(sha256sum /proc/$P/exe | cut -c1-8)"; echo "start: $(timeout 15 python3 ~/rows/reader.py | cut -c1-40); $(i)"
for k in $(seq 1 $1); do
  python3 ~/rows/tray.py row-tray-$k 9>&- 2>/dev/null & T=$!; sleep 2.5; o=$(timeout 15 python3 ~/rows/reader.py | cut -c1-40); a=$(i); kill $T; wait $T 2>/dev/null; sleep 1.5; r=$(timeout 15 python3 ~/rows/reader.py 2>/dev/null | cut -c1-30); b=$(i); q=$(pidof unity-panel-service)
  echo "$(date -u +%T.%N | cut -c1-12) round $k: icon there: $o; $a | gone: $r; $b | $([ "$q" = "$P" ] && echo goes on || echo "THE PANEL SERVICE ENDED, was $P, now $q")"; P=$q; sleep 0.5
done
ls -l --time-style=full-iso /var/crash | tail -n +2 | cut -c20-; journalctl --user -b --no-pager --since "-3 min" | grep -i "unity-panel-service" | grep -iE "main process|critical|assert" | tail -5 | cut -c1-200
