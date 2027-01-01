#!/bin/bash
# pages14.sh - target: Russian overview, a mouse click on each of the 22 pages; the window's name afterwards, the process still the same
export XDG_RUNTIME_DIR=/run/user/1000
D=$(dirname "$0")
n=0
for p in 316,215 434,215 552,215 670,215 788,215 906,215 316,405 434,405 552,405 670,405 788,405 906,405 1024,405 316,545 434,545 552,545 316,750 434,750 552,750 670,750 788,750 906,750; do
  n=$((n+1))
  a=$(bash "$D/rows14.sh" open ru | awk '{print $1}')
  echo 2020 | sudo -S -p "" python3 "$D/mouse.py" "${p%,*}" "${p#*,}" >/dev/null 2>&1
  sleep 4
  b=$(ps -C unity-control-c -o pid= | xargs)
  echo "$n at $p: $(bash "$D/s.sh" python3 "$D/title14.py") $([ "$a" = "$b" ] && echo "same process" || echo "PROCESS $a -> $b")"
done
bash "$D/rows14.sh" close
