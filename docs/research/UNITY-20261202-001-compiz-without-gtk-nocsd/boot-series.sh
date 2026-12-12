#!/bin/bash
# boot-series.sh TAG FIRST LAST - on builder: reboot target2 (a full guest boot each time) and run boot-check.sh
# once the session has settled (uptime >= 180 s and compiz at least 60 s old). Output goes to stdout.
set -u
tag=$1; first=$2; last=$3
for n in $(seq "$first" "$last"); do
  ssh -o ConnectTimeout=5 target2 'sudo systemctl reboot' > /dev/null 2>&1
  t0=$(date +%s)
  until ! ssh -o ConnectTimeout=3 -o BatchMode=yes target2 true 2> /dev/null; do
    sleep 2; [ $(( $(date +%s) - t0 )) -gt 120 ] && { echo "== $tag boot $n: guest did not go down"; exit 1; }
  done
  until ssh -o ConnectTimeout=5 -o BatchMode=yes target2 \
      'u=$(cut -d. -f1 /proc/uptime); c=$(pgrep -x compiz | head -1); [ "$u" -ge 180 ] && [ -n "$c" ] && [ "$(ps -o etimes= -p "$c" | tr -d " ")" -ge 60 ]' 2> /dev/null; do
    sleep 5; [ $(( $(date +%s) - t0 )) -gt 600 ] && { echo "== $tag boot $n: session did not settle in 600 s"; break; }
  done
  ssh -o ConnectTimeout=5 target2 "bash /home/mike/p1/boot-check.sh $tag $n" 2>&1
done
echo "== $tag series done $(date -u +%FT%TZ)"
