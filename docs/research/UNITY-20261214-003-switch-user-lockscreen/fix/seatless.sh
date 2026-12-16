#!/bin/bash
# seatless.sh - UNITY-20261214-003 on target2 (as mike over ssh): DESIGN test 10. Runs the installed
# indicator-session-service by hand from this ssh shell (logind's "auto" session is then the ssh session: class user,
# no seat), without XDG_SEAT/XDG_SEAT_PATH/XDG_SESSION_ID, on a private session bus (dbus-run-session) so it does not
# meet the session's own instance, with G_MESSAGES_DEBUG=all. After 8 s prints the system bus match rules of its
# connection (expected: none on a login1 or LightDM seat), then ends it and prints its warnings and debug lines.
set -u
export LC_ALL=C
B=/usr/lib/x86_64-linux-gnu/indicator-session/indicator-session-service
O=~/p1/seatless.out
echo "== seatless $(date -u +%FT%TZ); ssh session $XDG_SESSION_ID, seat '${XDG_SEAT:-}'"
env -u XDG_SEAT -u XDG_SEAT_PATH -u XDG_SESSION_ID -u DISPLAY G_MESSAGES_DEBUG=all dbus-run-session -- $B > $O 2>&1 &
sleep 8
pid=$(pgrep -u mike -n -x indicator-sessi)
echo "  hand-run service pid $pid (session $(cat /proc/$pid/sessionid 2>/dev/null)), XDG_SEAT* $(tr '\0' '\n' < /proc/$pid/environ | grep -cE '^XDG_(SEAT|SEAT_PATH|SESSION_ID)=')"
names=$(sudo busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ListNames --json=short \
  | python3 -c 'import json,sys; print(" ".join(n for n in json.load(sys.stdin)["data"][0] if n.startswith(":")))')
for n in $names; do
  np=$(busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s "$n" 2>/dev/null | awk '{print $2}')
  [ "$np" = "$pid" ] || continue
  echo "  system bus connection $n, match rules on seats:"
  sudo busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.Debug.Stats GetAllMatchRules --json=short \
    | python3 -c 'import json,sys; r=json.load(sys.stdin)["data"][0].get(sys.argv[1],[]); s=[x for x in r if "seat" in x.lower() or "DisplayManager" in x]; [print("    "+x) for x in s] or print("    none")' "$n"
done
kill -TERM $pid; sleep 1
echo "  output lines: $(wc -l < $O); warnings/criticals: $(grep -ciE 'warning|critical' $O)"
grep -iE 'utils|seat|session|warning|critical' $O | head -15 | sed 's/^/    /'
