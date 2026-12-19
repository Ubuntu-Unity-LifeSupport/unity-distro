#!/bin/bash
# peek.sh PID - UNITY-20261215-006: read-only view of a process's threads (state, wchan, signal masks) and its unit state.
P=${1:?pid}
echo "-- $(date -u +%T)Z pid $P unit $(systemctl --user show -p SubState --value indicator-keyboard.service) etimes $(ps -o etimes= -p $P 2>/dev/null)"
for t in /proc/$P/task/*; do
  echo "   tid ${t##*/} $(cat $t/comm) state $(awk '{print $3}' $t/stat) wchan $(cat $t/wchan) $(grep -E '^SigBlk' $t/status | tr -s '\t' ' ') $(grep -E '^SigPnd' $t/status | tr -s '\t' ' ')"
done
grep -E 'ShdPnd|SigCgt' /proc/$P/status | tr -s '\t' ' '
grep -E '^TracerPid' /proc/$P/status
