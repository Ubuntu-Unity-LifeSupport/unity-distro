#!/bin/bash
# launches.sh TAG - UNITY-20261212-022 race measurement on target2 (as mike over ssh), passive: start forks.bt in a
# system unit, launch applications the way a user does (dash search + Return, xdotool only), one every 15 s, then stop
# the trace. The trace goes to /var/log/t022/forks-TAG.txt; the launch times (CLOCK_MONOTONIC, same base as bpftrace's
# nsecs) to /var/log/t022/launches-TAG.txt.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
T=/var/log/t022/forks-$1.txt; L=/var/log/t022/launches-$1.txt
sudo systemd-run -q --unit=t022-forks-$1 sh -c "exec bpftrace -B line /home/mike/p1/forks.bt > $T 2>&1"
for i in $(seq 60); do sudo grep -q Attached "$T" 2>/dev/null && break; sleep 0.5; done
echo "compiz $cp" | sudo tee $L
for app in "$@"; do
  [ "$app" = "$1" ] && continue
  m=$(cut -d' ' -f1 /proc/uptime)
  xdotool key super; sleep 2; xdotool type --delay 80 "$app"; sleep 3
  echo "launch $app uptime $m (Return at $(cut -d' ' -f1 /proc/uptime))" | sudo tee -a $L
  xdotool key Return; sleep 15
done
sudo systemctl stop t022-forks-$1
echo "trace lines: $(sudo wc -l < $T)"
