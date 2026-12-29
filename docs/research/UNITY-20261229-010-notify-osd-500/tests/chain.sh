#!/bin/bash
# chain.sh PID - target, session of mike: after leak.py with that PID has ended, the other kinds one after the other
while [ -d "/proc/$1" ]; do sleep 5; done
for k in "image 1000" "icon 500" "long 500" "sync 1000"; do set -- $k; python3 ~/p4/leak.py "$2" "$1" > ~/p4/leak-$1.txt 2>&1; done
echo done > ~/p4/leak-done.txt
