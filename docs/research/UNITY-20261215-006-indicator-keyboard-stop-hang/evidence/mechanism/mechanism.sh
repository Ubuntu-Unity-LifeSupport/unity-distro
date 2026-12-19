#!/bin/bash
# mechanism.sh MODE RUN - UNITY-20261215-006 test b, on target with the test program sigtoy only (never the
# service): start `sigtoy MODE`, let bpftrace send it one SIGTERM at the entry of g_main_context_check_unlocked
# (context lock held), then after 5 s report whether it is still running, its main thread's wchan and
# signal masks. A program still running is ended with SIGKILL.
set -u
MODE=${1:?mode}; RUN=${2:?run}; cd /var/tmp/a-1215-006b
./sigtoy "$MODE" > toy-$MODE-$RUN.out 2>&1 & T=$!
sleep 1
sudo timeout 20 bpftrace --unsafe -B line term-in-check.bt > bt-$MODE-$RUN.out 2>&1
sleep 5
echo "== $MODE run $RUN $(date -u +%T)Z: $(grep -h SIGTERM bt-$MODE-$RUN.out | head -1)"
echo "   program output: $(tr '\n' ' ' < toy-$MODE-$RUN.out)"
if kill -0 $T 2>/dev/null; then
  echo "   STILL RUNNING 5 s after SIGTERM: state $(awk '{print $3}' /proc/$T/stat) wchan $(cat /proc/$T/wchan) threads $(ls /proc/$T/task | wc -l)"
  grep -E 'SigBlk|SigPnd|ShdPnd|SigCgt' /proc/$T/status | tr -s '\t' ' ' | sed 's/^/   /'
  sudo cat /proc/$T/stack 2>/dev/null | head -6 | sed 's/^/   kstack /'
  kill -KILL $T; wait $T 2>/dev/null; echo "   ended with SIGKILL"
else
  wait $T; echo "   exited by itself, status $?"
fi
