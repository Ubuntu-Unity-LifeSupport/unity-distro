#!/bin/bash
# tapk.sh TAG - builder (UNITY-20261225-008): 30 plain Super taps at each of two lengths with the key-only kernel
# probe (keyonly.bt) running on target; read by tapkeys.py. Every remote step has a time limit.
cd /home/claude/work/a/1225-008 || exit 1; T=$1-tapk
test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $T"; exit 3; }
echo "== tap with the key probe, $T, builder load $(cut -d' ' -f1 /proc/loadavg) $(date -u +%T)"
timeout 120 scp -q keyonly.bt tap.py target:p4/ || { echo "FAILED copy"; exit 4; }
timeout 900 ssh target "cd ~/p4; export DISPLAY=:0; sudo sh -c 'bpftrace -B line /home/mike/p4/keyonly.bt > /home/mike/p4/$T.trace 2>&1 & echo \$! > /run/t8.pid'; sleep 5; python3 tap.py $T 30 > $T.txt 2>&1; sleep 1; sudo kill -INT \$(sudo cat /run/t8.pid); sleep 1; loginctl show-seat seat0 -p ActiveSession; cat /sys/class/tty/tty0/active" || { echo "FAILED row $(date -u +%T)"; exit 4; }
timeout 120 scp -q target:p4/$T.txt target:p4/$T.trace rows/; head -1 rows/$T.txt | cut -c1-150
bash tapcount.sh $T; python3 tapkeys.py rows/$T.txt rows/$T.trace pics/$T $T > rows/$T-read.txt; tail -2 rows/$T-read.txt
echo "end $T $(date -u +%T)"
