#!/bin/bash
# r13.sh CASE SECONDS - target: rows13.py in the background, output in ~/p4/r13-CASE.txt
nohup bash ~/p4/s.sh python3 ~/p4/rows13.py $1 $2 > ~/p4/r13-$1.txt 2>&1 < /dev/null &
