#!/bin/bash
# row.sh TAG MAXRUNS MAXABORTS [c4 [key [STOP-AT-N-SURVIVED]]] (the before row: without c4; the after row: with c4) - builder (UNITY-20261226-001): the row that gave the abort (owed3.py: a
# picture every few seconds, under the tracer q.bt), repeated on target; after each run the journal's abort lines and
# compiz's pid. Stops at MAXABORTS aborts or MAXRUNS runs. Meant to run beside a real load on the builder; the load
# and target's own load are printed per run. Every remote step has a time limit.
cd /home/claude/work/a/private-1226-001 || exit 1; T=$1; MAXR=$2; MAXA=$3; A=0
test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present"; exit 3; }
timeout 120 scp -q q.bt /home/claude/work/a/1225-008/owed3.py target:p4/ || exit 4
echo "$T start $(date -u +%T); $(timeout 30 ssh target 'echo "unity $(dpkg-query -W -f "\${Version}" unity) compiz $(dpkg-query -W -f "\${Version}" compiz-core) compiz pid $(pidof compiz)"')"
for r in $(seq $MAXR); do
  test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before run $r"; exit 3; }
  N=$T-r$r; S=$(timeout 20 ssh target 'date +"%Y-%m-%d %H:%M:%S"'); P0=$(timeout 20 ssh target pidof compiz); L=$(cut -d' ' -f1 /proc/loadavg)
  timeout 60 ssh target 'export DISPLAY=:0; pidof unity-control-center > /dev/null || (setsid unity-control-center >/dev/null 2>&1 & sleep 4)'
  timeout 600 ssh target "cd ~/p4; export DISPLAY=:0; sudo sh -c 'bpftrace -B line /home/mike/p4/q.bt > /home/mike/p4/$N.trace 2>&1 & echo \$! > /run/t8.pid'; sleep 7; python3 owed3.py $N > $N.txt 2>&1; sleep 1; sudo kill -INT \$(sudo cat /run/t8.pid); sleep 1" || echo "  run $r: remote step failed or timed out"
  timeout 120 scp -q target:p4/$N.txt target:p4/$N.trace rows/
  R=$(timeout 60 ssh target "echo \"aborts \$(journalctl -b --since '$S' --no-pager | grep -c 'invalid pointer') dumps \$(journalctl -b --since '$S' --no-pager | grep -c 'unity7.service: Main process exited, code=dumped') pid \$(pidof compiz) load \$(cut -d' ' -f1 /proc/loadavg)\"; for p in \$(pidof apport-gtk); do kill \$p; done; for p in \$(pidof soffice.bin); do kill \$p; done")
  QF=$(grep -c "XQueryTree returned 0" rows/$N.trace); QR=$(grep -c "XQueryTree returned 0 window 0x[0-9a-f]* in-reparent 1" rows/$N.trace); RE=$(grep -c "REPARENT enter" rows/$N.trace); PIC=$(grep -c "^cycle" rows/$N.txt)
  n=$(echo "$R" | awk '{print $2}'); A=$((A + n))
  echo "run $r $(date -u +%T): builder load $L; compiz pid before $P0; after: $R; presses with a picture $PIC; reparent() entered $RE; XQueryTree failed $QF (inside reparent() $QR); aborts so far $A"
  grep "XQueryTree returned 0" rows/$N.trace | sed "s/^/    run $r failed call: /"
  if [ "$4" = c4 ]; then timeout 120 scp -q c4check.sh target:p4/; timeout 120 ssh target "bash ~/p4/c4check.sh $N" | sed 's/^/    /'; if [ "$5" = key ]; then timeout 60 scp -q c4key.sh target:p4/; timeout 60 ssh target "bash ~/p4/c4key.sh $N" | sed 's/^/    /'; fi; mkdir -p pics; timeout 60 scp -q "target:p4/$N-c4-*.png" pics/; fi
  SURV=$((${SURV:-0} + QR)); if [ -n "$6" ] && [ "$SURV" -ge "$6" ] && [ "$A" -eq 0 ]; then echo "stopping: $SURV survived failed calls reached"; break; fi
  [ "$A" -ge "$MAXA" ] && break
done
echo "$T done $(date -u +%T): runs $r, aborts $A"
