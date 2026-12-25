#!/bin/bash
# run.sh NAME DRIVER ARGS... - builder: start count.bt on target, run the driver there, stop the tracer, fetch both files
# into rows/NAME.txt and rows/NAME.trace. Stops if ~/coordinator/PAUSE exists.
test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present"; exit 3; }
N=$1; shift; cd /home/claude/work/a/1225-008 || exit 1
scp -q count.bt "$1" target:p4/ || exit 1
ssh target "cd ~/p4; export DISPLAY=:0; sudo sh -c 'bpftrace -B line /home/mike/p4/count.bt > /home/mike/p4/$N.trace 2>&1 & echo \$! > /run/t8.pid'; sleep 7; python3 $* > $N.txt 2>&1; sleep 1; sudo kill -INT \$(sudo cat /run/t8.pid); sleep 1; head -3 $N.trace | grep -i 'error\|warn' | head -2"
scp -q target:p4/$N.txt target:p4/$N.trace rows/
