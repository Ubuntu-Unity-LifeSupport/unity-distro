#!/bin/bash
# bootreport.sh TAG - UNITY-20261214-002 on target2 (as mike): after a cold boot, when compiz is 60 s old, every
# ibus-daemon exec and exit in this boot's trace (trace/execs.bt), the running ibus-daemon processes with their units,
# and the logind sessions.
set -u
F=$(ls -t /var/log/t002/execs-*.txt | head -1)
echo "== boot $1 $(date -u +%FT%TZ) boot $(uptime -s) $(timedatectl show -p NTPSynchronized) trace $(basename $F)"
grep -E "argv: [^ ]*ibus-daemon" "$F" | sed 's/^/   /'
grep -E 'exit pid=([0-9]+) tid=\1 comm=ibus-daemon' "$F" | sed 's/^/   /'
for p in $(pgrep -x ibus-daemon); do
  echo "   running $p in $(sed -n 's|^0::||p' /proc/$p/cgroup): $(tr '\0' ' ' < /proc/$p/cmdline)"
done
loginctl list-sessions --no-legend | while read s rest; do echo "   session $s $(loginctl show-session $s -p Class -p Seat -p State | tr '\n' ' ')"; done
