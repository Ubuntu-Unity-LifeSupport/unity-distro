#!/bin/bash
# lockstate.sh LABEL - UNITY-20261220-002 on target2 (as mike over ssh): the lock state as the user manager, logind and
# the session bus see it. Read-only.
#   - user manager pid; unity-screen-locked.target and unity-panel-service-lockscreen.service states; lock guard units;
#   - seat0 session(s) of mike: LockedHint, Active, Display;
#   - org.gnome.ScreenSaver owner and GetActive; Unity's IsLocked (com.canonical.Unity.Session);
#   - unity7.service and compiz.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
echo "== lockstate ${1:-} $(date -u +%FT%TZ) boot $(uptime -s), unity $(dpkg-query -W -f='${Version}' unity), unity-session $(dpkg-query -W -f='${Version}' unity-session)"
echo "  user manager pid $(systemctl show user@1000.service -p MainPID --value) since $(systemctl show user@1000.service -p ActiveEnterTimestamp --value)"
for u in unity-screen-locked.target unity-panel-service-lockscreen.service unity7.service; do
  echo "  $u: $(systemctl --user show $u -p ActiveState -p SubState -p ActiveEnterTimestamp 2>/dev/null | tr '\n' ' ')"
done
echo "  lock guard units: $(systemctl --user list-units --all --no-legend --plain 'unity-lock-guard*' 2>/dev/null | awk '{print $1"="$3"/"$4}' | tr '\n' ' ')"
for s in $(loginctl list-sessions --no-legend | awk '$3=="mike" && $6=="user" && $4=="seat0"{print $1}'); do
  echo "  session $s: $(loginctl show-session $s -p LockedHint -p Active -p Display -p State | tr '\n' ' ')"
done
o=$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.gnome.ScreenSaver 2>/dev/null | tr -d "(),'")
op=""; [ -n "$o" ] && op=$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID $o 2>/dev/null | grep -oE '[0-9]+' | tail -1)
echo "  org.gnome.ScreenSaver owner ${o:-none} pid ${op:-?} ($( [ -n "$op" ] && cat /proc/$op/comm 2>/dev/null)), GetActive $(timeout 3 gdbus call --session -d org.gnome.ScreenSaver -o /org/gnome/ScreenSaver -m org.gnome.ScreenSaver.GetActive 2>&1 | tr -d '\n')"
echo "  Unity IsLocked $(timeout 3 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>&1 | tr -d '\n'); compiz $(pgrep -u mike -x compiz | tr '\n' ' ') light-locker $(pgrep -u mike -x light-locker | tr '\n' ' ')"
