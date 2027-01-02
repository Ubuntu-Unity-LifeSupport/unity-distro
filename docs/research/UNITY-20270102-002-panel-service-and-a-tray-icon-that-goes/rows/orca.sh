#!/bin/bash
# orca.sh ROUNDS - guest: Orca runs; each round a program with a menu is opened and closed and another reader starts. Does unity-panel-service go on; how many objects does it hold (its answer to a new reader, org.a11y.atspi.Cache.GetItems)
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
O=$(gsettings get org.gnome.desktop.interface toolkit-accessibility); P0=$(pidof unity-panel-service)
echo "$(date -u +%FT%TZ) unity-services $(dpkg-query -W -f '${Version}' unity-services), panel service $P0, toolkit-accessibility $O"
mem() { awk '/VmRSS/{print $2}' /proc/$(pidof unity-panel-service)/status; }
systemd-run --user --quiet --collect --unit roworca --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY orca --replace 9>&-; sleep 8; echo "orca runs: $(pgrep -xc orca)"; P=$(pidof unity-panel-service)
for k in $(seq 1 $1); do
  prog=$([ $((k % 2)) = 1 ] && echo pluma || echo mate-calc)
  systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $prog; sleep 3.5; a=$(timeout 15 python3 ~/rows/reader.py 2>/dev/null); kill $(pidof $prog); sleep 1.5; b=$(timeout 15 python3 ~/rows/reader.py 2>/dev/null)
  q=$(pidof unity-panel-service); echo "$(date -u +%T) round $k, $prog open: $a | closed: $b | $(timeout 10 python3 ~/rows/items.py 2>&1 | tail -1) | $(mem) kB"
  [ "$q" = "$P" ] || { echo "   THE PANEL SERVICE ENDED ($P), new: $q"; P=$q; ls -la --time-style=full-iso /var/crash | grep panel; }
done
systemctl --user stop roworca 2>/dev/null; gsettings set org.gnome.desktop.interface toolkit-accessibility $O; sleep 1; echo "orca runs: $(pgrep -xc orca); toolkit-accessibility $(gsettings get org.gnome.desktop.interface toolkit-accessibility)"; ls /var/crash
