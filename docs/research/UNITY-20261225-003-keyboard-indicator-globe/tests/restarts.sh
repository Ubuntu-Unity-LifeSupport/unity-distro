#!/bin/bash
# restarts.sh TAG N - test machine, as mike, session open and unlocked (UNITY-20261225-003, seen by the way): does the
# keyboard indicator stay in the panel when its service is restarted N times in a running session? After each
# restart: 4 s wait, a screenshot of the panel's right end, the service's PID, and whether the panel service logged
# that it could not activate the indicator. The pictures are compared with the one before by the caller.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority
cd /home/mike/p3; a=$(date +%s)
echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-keyboard) pid $(pidof indicator-keyboard-service); panel service pid $(pidof unity-panel-service); unity $(dpkg-query -W -f '${Version}' unity)"
gnome-screenshot -f $1-00.png 2>/dev/null
for i in $(seq -w 1 "$2"); do
  systemctl --user restart indicator-keyboard.service; sleep 4
  gnome-screenshot -f $1-$i.png 2>/dev/null
  echo "  restart $i: pid $(pidof indicator-keyboard-service); exports: $(python3 kdump.py 2>/dev/null | head -1 | cut -c1-70)"
done
echo "  panel service lines: $(journalctl --user --no-pager -o cat --since @$a | grep -c 'Could not activate service .indicator-keyboard')  x 'Could not activate service indicator-keyboard'; panel service pid now $(pidof unity-panel-service)"
