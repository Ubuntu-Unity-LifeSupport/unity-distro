#!/bin/bash
# replaceloop.sh N - UNITY-20261214-002, DC condition 7 repeated, on target2 (as mike over ssh, sudo): N rounds of
# func.sh replace (an `ibus-daemon --replace --panel disable --xim` started against the session's daemon, then
# Logout(1)). Each round waits 100 s after the logout and reports how indicator-keyboard.service stopped (seconds from
# "Stopping" to "Stopped", and whether its stop timed out), whether the old session is gone, and any ibus-daemon left;
# then starts the next session with `systemctl restart lightdm`.
set -u
for i in $(seq 1 "$1"); do
  until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
  t0=$(date '+%F %T')
  bash /home/mike/p1/func.sh replace | grep -E '^==|old session'
  sleep 100
  J=$(sudo journalctl _UID=1000 -b --since "$t0" --no-pager -o short-monotonic | grep 'indicator-keyboard.service')
  a=$(echo "$J" | grep -m1 'Stopping indicator-keyboard' | sed 's/^\[ *\([0-9.]*\)\].*/\1/')
  b=$(echo "$J" | grep -m1 'Stopped indicator-keyboard' | sed 's/^\[ *\([0-9.]*\)\].*/\1/')
  to=$(echo "$J" | grep -c 'timed out')
  echo "ROUND $i: indicator-keyboard stop $(awk -v a="${a:-0}" -v b="${b:-0}" 'BEGIN{printf "%.2f", b-a}') s, timed out: $to; seat0 sessions: $(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $3}' | tr '\n' ' '); ibus-daemon left: $(pgrep -x ibus-daemon | tr '\n' ' ')"
  sudo systemctl restart lightdm; sleep 10
done
