#!/bin/bash
# warm.sh TAG [SECS] - target, as mike: one login of mike by autologin with a
# warm disk; when did the script and nemo-desktop start, when came the area
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000
f=~/p4/nemo/warm-$1.txt
S systemctl stop lightdm; sleep 3; S systemctl start lightdm
for i in $(seq 1 200); do timeout 2 xprop -root _NET_SUPPORTED > /dev/null 2>&1 && break; sleep 0.1; done
nohup python3 ~/p4/areawatch.py 40 > "$f" 2>&1 < /dev/null &
sleep 0.3
for i in $(seq 1 400); do
  pgrep -u mike -x nemo-desktop > /dev/null && { echo "$(gnudate +%s.%N | cut -c1-14) RUNS nemo-desktop itself" >> "$f.runs"; break; }
  sleep 0.05
done
sleep "${2:-10}"
b=$(awk '/btime/{print $2}' /proc/stat)
{
  for x in compiz nemo-desktop; do
    p=$(pgrep -u mike -f "^[^ ]*/$x|^$x" | head -1)
    awk -v n="$x" -v b="$b" '{printf "%.3f START %s\n", b + $22 / 100, n}' "/proc/$p/stat"
  done
  grep "\[" "$f" | grep -v "\[0, 0, 1280, 800\]" | tail -1; tail -1 "$f.runs"
} | sort -n | awk -v t="$1" 'NR==1{t0=$1; printf "%s: ", t} {printf "%+.2f %s %s; ", $1-t0, $2, ($2=="START"||$2=="RUNS")?$3:""} END{print ""}'
