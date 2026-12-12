#!/bin/bash
# cold-check.sh TAG N - on builder, after a cold start of target2 (guest poweroff over ssh, wait_for_state poweroff,
# start_vm headless; those steps are driven from the agent's session): wait until uptime >= 180 s and compiz is at
# least 60 s old, then run boot-check.sh once. Prints its record on stdout.
set -u
t0=$(date +%s)
until ssh -o ConnectTimeout=5 -o BatchMode=yes target2 \
    'u=$(cut -d. -f1 /proc/uptime); c=$(pgrep -x compiz | head -1); [ "$u" -ge 180 ] && [ -n "$c" ] && [ "$(ps -o etimes= -p "$c" | tr -d " ")" -ge 60 ]' 2> /dev/null; do
  sleep 5
  if [ $(( $(date +%s) - t0 )) -gt 600 ]; then echo "== $1 boot $2: session did not settle in 600 s"; break; fi
done
ssh -o ConnectTimeout=5 target2 "bash /home/mike/p1/boot-check.sh $1 $2" 2>&1
