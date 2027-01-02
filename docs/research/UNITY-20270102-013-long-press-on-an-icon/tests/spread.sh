#!/bin/bash
# spread.sh - target: Pluma with two windows is active; ten presses of 400 ms on its icon, then ten of 80: the spread is open after every second one
cd ~/p4; export LC_ALL=C.UTF-8; bash s.sh python3 kb.py key esc sleep:1.5
for m in 400 80; do r=""; for i in 1 2 3 4 5 6 7 8 9 10; do echo 2020 | sudo -S -p "" python3 press.py 32 416 $m; sleep 1.5; r="$r$(bash s.sh python3 grab.py)"; done; echo "$(date -u +%T) presses of $m ms, spread open after each: $r"; done
