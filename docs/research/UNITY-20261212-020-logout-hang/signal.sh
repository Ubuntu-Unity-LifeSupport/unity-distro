#!/bin/bash
# signal.sh TAG - UNITY-20261212-020 design evidence, runs as root in its own transient unit on target2. Passive:
# every 0.2 s for 40 s from just before `systemctl restart lightdm`, logs mike's logind sessions with their State,
# Class, Type and Seat, the user's Display session and its State, whether :0 has a live X socket, and unity7's state
# and NRestarts in mike's user manager. Answers which signal tells "no live graphical session" at the moment
# unity7.service auto-restarts after X loss.
set -u
OUT=/var/log/t020/signal-$1.txt
mkdir -p /var/log/t020
exec > "$OUT" 2>&1
echo "== signal $1 start uptime $(cut -d' ' -f1 /proc/uptime)"
for i in $(seq 200); do
  t=$(cut -d' ' -f1 /proc/uptime)
  ses=$(loginctl list-sessions --no-legend | awk '$3=="mike" {print $1}' | while read s; do
    printf '%s:%s/%s/%s/%s ' "$s" "$(loginctl show-session "$s" -p State --value 2>/dev/null)" "$(loginctl show-session "$s" -p Class --value 2>/dev/null)" \
      "$(loginctl show-session "$s" -p Type --value 2>/dev/null)" "$(loginctl show-session "$s" -p Seat --value 2>/dev/null)"; done)
  d=$(loginctl show-user mike -p Display --value 2>/dev/null)
  ds=$( [ -n "$d" ] && loginctl show-session "$d" -p State --value 2>/dev/null)
  x=$( [ -S /tmp/.X11-unix/X0 ] && echo X0 || echo noX0)
  u=$(systemctl --user -M mike@ show -p ActiveState -p SubState -p NRestarts unity7.service 2>/dev/null | tr '\n' ' ')
  echo "t=$t display=$d:$ds $x | $ses| unity7 $u"
  sleep 0.2
done
echo "== signal end"
