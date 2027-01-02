#!/bin/bash
# after.sh - target: xterm closed (it lets the keyboard go), the icon clicked twice; the two windows of Pluma closed by Ctrl+Q, two new ones opened, the icon clicked four times
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; S python3 press.py 519 96 80; sleep 2; echo "xterm runs $(ps -C xterm -o pid= | wc -l), keyboard held $(bash s.sh python3 grab.py)"
bash secure.sh click 2; ps -C xterm,pluma -o pid= | xargs -r kill; sleep 2
for i in 1 2; do (bash s.sh pluma --new-window > /dev/null 2>&1 &); sleep 4; done; echo "two new windows"; bash secure.sh click 4
sleep 6; echo "now compiz $(ps -C compiz -o pid= | tr -d ' ')"; bash s.sh python3 kb.py wins | tail -5
