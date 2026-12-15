#!/bin/bash
# capture.sh TAG SCOPE - UNITY-20261214-001, runs as root in its own transient unit on target2 (not in mike's
# session). Passive: every 0.5 s for 90 s, one list-jobs call and one list-units call against mike's user manager,
# plus the session scope's process list read from cgroupfs. If the scope still exists after 30 s, it records once the
# per-process facts (wchan, State, cgroup) and each running job's unit settings. No signals, no debugger.
set -u
TAG=$1; SCOPE=$2
OUT=/var/log/t001/cap-$TAG.txt
CG=/sys/fs/cgroup/user.slice/user-1000.slice/$SCOPE
mkdir -p /var/log/t001
exec > "$OUT" 2>&1
echo "== capture $TAG scope $SCOPE start $(date -u +%T.%N | cut -c1-12)Z uptime $(cut -d' ' -f1 /proc/uptime)"
facts_done=0
declare -A run
for i in $(seq 180); do
  t=$(cut -d' ' -f1 /proc/uptime)
  if [ -d "$CG" ]; then n=$(wc -l < "$CG/cgroup.procs"); else n=gone; fi
  echo "-- t=$t scope_procs=$n"
  systemctl --user -M mike@ list-jobs --no-legend 2>/dev/null | sed 's/^/   job: /'
  systemctl --user -M mike@ list-units --no-legend --state=deactivating,activating 2>/dev/null | sed 's/^/   unit: /'
  stopping=$(systemctl --user -M mike@ list-jobs --no-legend 2>/dev/null | awk '$3=="stop" && $4=="running" {print $2}' | head -1)
  if [ -n "$stopping" ]; then run[$stopping]=$(( ${run[$stopping]:-0} + 1 )); fi
  if [ $facts_done -eq 0 ] && { { [ "$n" != gone ] && [ $i -ge 60 ]; } || { [ -n "$stopping" ] && [ ${run[$stopping]} -ge 40 ]; }; }; then
    facts_done=1
    echo "== HUNG facts at t=$t"
    [ -n "$stopping" ] && { UC=/sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/app.slice/$stopping; [ -d "$UC" ] || UC=$(find /sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service -maxdepth 3 -type d -name "$stopping" | head -1); echo "   stop running for ${run[$stopping]} ticks: $stopping, cgroup $UC"; for q in $(cat "$UC/cgroup.procs" 2>/dev/null); do echo "   unit pid $q $(tr '\0' ' ' < /proc/$q/cmdline | cut -c1-100) | $(grep '^State' /proc/$q/status) | wchan $(cat /proc/$q/wchan) | ppid $(awk '/^PPid/ {print $2}' /proc/$q/status)"; done; }
    [ -d "$CG" ] && for p in $(cat "$CG/cgroup.procs"); do
      echo "   pid $p $(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-100) | $(grep '^State' /proc/$p/status) | wchan $(cat /proc/$p/wchan) | $(cat /proc/$p/cgroup)"
    done
    for u in $(systemctl --user -M mike@ list-jobs --no-legend 2>/dev/null | awk '{print $2}'); do
      echo "   job unit $u: $(systemctl --user -M mike@ show -p Job -p ActiveState -p SubState -p TimeoutStopUSec -p ExecStop -p MainPID "$u" | tr '\n' ' ' | cut -c1-400)"
      m=$(systemctl --user -M mike@ show -p MainPID --value "$u")
      [ -n "$m" ] && [ "$m" != 0 ] && echo "     main $m $(tr '\0' ' ' < /proc/$m/cmdline | cut -c1-100) | $(grep '^State' /proc/$m/status) | wchan $(cat /proc/$m/wchan)"
    done
  fi
  [ "$n" = gone ] && [ -z "$(systemctl --user -M mike@ list-jobs --no-legend 2>/dev/null)" ] && { echo "== scope gone and no jobs at t=$t"; break; }
  sleep 0.5
done
echo "== capture end $(date -u +%T)Z"
