#!/bin/bash
# who.sh key|cmd N GAP [OPEN] - target, session of mike (UNITY-20261225-009): opens the trash N times by Super+T or by "gio open trash:";
# which programs are started (bpftrace on execve), is an old nemo there, does a window come; then the window is closed after OPEN s, GAP s wait
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1
export LC_ALL=C.UTF-8
S sh -c 'bpftrace -e "tracepoint:syscalls:sys_enter_execve { printf(\"%llu %d %s %s\n\", nsecs, pid, comm, str(args->filename)); } tracepoint:sched:sched_process_exit /comm == \"nemo\"/ { printf(\"%llu %d %s exit\n\", nsecs, pid, comm); }" > /tmp/who.bt 2>/dev/null & echo $! > /tmp/who.pid'
sleep 6
wins() { python3 kb.py wins | sed 's/^..//'; }
ok=0
for i in $(seq 1 "$2"); do
  old=$(ps -C nemo -o pid=,etimes= | tr -s ' ' | tr '\n' ';'); m=$(wc -l < /tmp/who.bt)
  if [ "$1" = key ]; then python3 kb.py key super+t; else gio open trash: 2>&1 | head -2; fi
  n=0; for w in $(seq 1 16); do n=$(wins | grep -c Корзина); [ "$n" -gt 0 ] && break; sleep 0.2; done
  [ "$n" -gt 0 ] && { r=opened; ok=$((ok + 1)); } || r=NOTHING
  echo "$(date -u +%T) $1 $i: nemo before '$old' -> $r; nemo after '$(ps -C nemo -o pid=,etimes= | tr -s ' ' | tr '\n' ';')'"
  tail -n +$((m + 1)) /tmp/who.bt | grep -ai "nemo\|gio-launch" | awk '{print "        " $2, $3, $4}' | head -6
  [ "$n" -gt 0 ] && { sleep "${4:-0}"; python3 kb.py key alt+f4; }
  sleep "$3"
done
echo "$1, open ${4:-0} s, gap $3: $ok of $2"
S sh -c 'kill $(ps -C bpftrace -o pid=)'
