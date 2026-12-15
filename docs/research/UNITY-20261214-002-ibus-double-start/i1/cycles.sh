#!/bin/bash
# cycles.sh FIRST LAST - UNITY-20261214-002 I1, DC condition 3, on target2 (as mike over ssh, sudo): lightdm-restart
# cycles L<FIRST>..L<LAST> under a running session (the case that gave 6 double starts in 12 on +unity18). Each cycle
# notes the trace length, restarts lightdm and runs check.sh on the trace lines written since.
set -u
for i in $(seq "$1" "$2"); do
  F=$(ls -t /var/log/t002/execs-*.txt | head -1); n0=$(wc -l < "$F")
  sudo systemctl restart lightdm
  sleep 10
  bash /home/mike/p1/check.sh "L$i" "$n0"
done
