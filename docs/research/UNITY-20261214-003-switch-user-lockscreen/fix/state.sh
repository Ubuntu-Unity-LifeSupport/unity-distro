#!/bin/bash
# state.sh - UNITY-20261214-003 on target2 (as mike over ssh), in a Unity session at least 60 s old: what mike's
# indicator-session-service found. Prints its pid, version and whether it runs the installed binary, its XDG_SEAT*
# environment (expected: none), the switch-to-user state (active-user, logged-in-users), and the system bus match rules
# of its connection(s): a login1 seat proxy subscribes to path /org/freedesktop/login1/seat/<seat>, a LightDM seat
# proxy to /org/freedesktop/DisplayManager/Seat<n>. Then its journal lines since it started.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}')
pid=$(systemctl --user show -p MainPID --value indicator-session.service)
echo "== state $(date -u +%FT%TZ) boot $(uptime -s); seat0 session of mike: $S; indicator-session $(dpkg-query -W -f='${Version}' indicator-session)"
echo "  service pid $pid, started $(ps -o lstart= -p $pid), binary: $(sudo cat /proc/$pid/maps | awk '/indicator-session-service/{print $6, $7}' | sort -u | tr '\n' ' ')"
echo "  XDG_SEAT* in its environment: $(sudo cat /proc/$pid/environ | tr '\0' '\n' | grep -cE '^XDG_(SEAT|SEAT_PATH|SESSION_ID)=')"
gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.DescribeAll \
  | grep -oE "'switch-to-(greeter|user|guest)': \([^)]*\)" | sed 's/^/  /'
names=$(sudo busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ListNames --json=short \
  | python3 -c 'import json,sys; print(" ".join(n for n in json.load(sys.stdin)["data"][0] if n.startswith(":")))')
for n in $names; do
  np=$(busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s "$n" 2>/dev/null | awk '{print $2}')
  [ "$np" = "$pid" ] || continue
  echo "  system bus connection $n of pid $pid, match rules on seats and sessions:"
  sudo busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.Debug.Stats GetAllMatchRules --json=short \
    | python3 -c 'import json,sys; r=json.load(sys.stdin)["data"][0].get(sys.argv[1],[]); [print("    "+x) for x in r if "seat" in x.lower() or "session" in x.lower() or "DisplayManager" in x]' "$n"
done
echo "  journal of the service since it started:"
journalctl --user -b _PID=$pid --no-pager -o short-monotonic 2>/dev/null | tail -n +2 | sed 's/^/    /' | head -20
journalctl --user -b -u indicator-session.service --since "$(ps -o lstart= -p $pid | xargs -I{} date -d {} '+%F %T')" --no-pager -o short-monotonic | grep -v -- '-- ' | sed 's/^/    unit: /' | head -10
