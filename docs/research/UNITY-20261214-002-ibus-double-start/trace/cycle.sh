#!/bin/bash
# cycle.sh TAG - UNITY-20261214-002 on target2 (as mike over ssh, sudo): one logout/login through `systemctl restart
# lightdm` (a fresh autologin session), with trace/execs.bt running since boot. Waits until the new compiz is 60 s old,
# then prints every ibus-daemon exec since the restart (with parent), the running ibus-daemon processes (start, unit,
# cmdline), and all logind sessions with their state, to see whether an instance stays in the closed session.
set -u
TAG=$1
F=$(ls -t /var/log/t002/execs-*.txt | head -1); n0=$(wc -l < "$F")
echo "== cycle $TAG $(date -u +%FT%TZ) boot $(uptime -s)"
echo "   before: $(for p in $(pgrep -x ibus-daemon); do echo -n "$p[$(sed -n 's|^0::.*/||p' /proc/$p/cgroup)] "; done)"
sudo systemctl restart lightdm
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
tail -n +$((n0 + 1)) "$F" | grep -E "argv: [^ ]*ibus-daemon" | sed 's/^/   /'
tail -n +$((n0 + 1)) "$F" | grep -E 'exit pid=([0-9]+) tid=\1 comm=ibus-daemon' | sed 's/^/   /'
for p in $(pgrep -x ibus-daemon); do
  echo "   running $p since $(ps -o lstart= -p $p | xargs) in $(sed -n 's|^0::||p' /proc/$p/cgroup): $(tr '\0' ' ' < /proc/$p/cmdline)"
done
loginctl list-sessions --no-legend | while read s u n seat l c t i st; do echo "   session $s seat=$seat class=$c state=$(loginctl show-session $s -p State --value)"; done
