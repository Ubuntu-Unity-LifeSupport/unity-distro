#!/bin/bash
# greeter-rules.sh - UNITY-20261214-003 on target2 (as mike over ssh), while unity-greeter is up: DESIGN test 7 with the
# gated build. For the lightdm user's indicator-session-service: version, XDG_SEAT* count in its environment (read as
# root), its switch-to-* action state, the system bus match rules of its connection on seats (expected: none, as
# before: logind's auto session is class greeter and is rejected), and its journal warnings.
set -u
export LC_ALL=C
R=/run/user/109
pid=$(ps -u lightdm -o pid=,args= | awk '/[i]ndicator-session-service/{print $1}')
echo "== greeter rules $(date -u +%FT%TZ); greeter-session $(lightdm --show-config 2>&1 | awk -F= '/greeter-session/{print $2}'); indicator-session $(dpkg-query -W -f='${Version}' indicator-session)"
echo "  lightdm's indicator-session-service pid $pid, $(sudo cat /proc/$pid/cgroup)"
echo "  XDG_SEAT* in its environment: $(sudo cat /proc/$pid/environ | tr '\0' '\n' | grep -cE '^XDG_(SEAT|SEAT_PATH|SESSION_ID)=') of $(sudo cat /proc/$pid/environ | tr '\0' '\n' | wc -l) variables"
sudo -u lightdm env DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.DescribeAll 2>&1 \
  | grep -oE "'switch-to-[a-z-]+': \([^)]*\)" | sed 's/^/  /'
names=$(sudo busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ListNames --json=short \
  | python3 -c 'import json,sys; print(" ".join(n for n in json.load(sys.stdin)["data"][0] if n.startswith(":")))')
for n in $names; do
  np=$(busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s "$n" 2>/dev/null | awk '{print $2}')
  [ "$np" = "$pid" ] || continue
  echo "  system bus connection $n, match rules on seats:"
  sudo busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.Debug.Stats GetAllMatchRules --json=short \
    | python3 -c 'import json,sys; r=json.load(sys.stdin)["data"][0].get(sys.argv[1],[]); s=[x for x in r if "seat" in x.lower() or "DisplayManager" in x]; [print("    "+x) for x in s] or print("    none")' "$n"
done
echo "  warnings of pid $pid: $(sudo journalctl -b _PID=$pid --no-pager | grep -ciE 'assert|warn|crit')"
