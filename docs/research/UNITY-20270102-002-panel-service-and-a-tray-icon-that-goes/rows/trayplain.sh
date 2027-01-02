#!/bin/bash
# trayplain.sh ROUNDS - guest, control: the same program comes and goes, nobody reads the panel
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
n() { journalctl --user -b --no-pager | grep -c "unity-panel-service.service: Main process exited"; }
a=$(n); P=$(pidof unity-panel-service); for k in $(seq 1 $1); do python3 ~/rows/tray.py plain-$k 2>/dev/null & T=$!; sleep 2.5; kill $T; wait $T 2>/dev/null; sleep 1.5; done
echo "$(date -u +%T) $1 rounds without a reader: service $P then, $(pidof unity-panel-service) now; ends counted in the journal: $(($(n) - a))"
