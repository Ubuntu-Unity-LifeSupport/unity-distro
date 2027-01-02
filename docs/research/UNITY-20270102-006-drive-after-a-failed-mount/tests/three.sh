#!/bin/bash
# three.sh [PAUSE] - target: the password cancelled twice, PAUSE s after each, then given; how many windows of the drive come
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; S() { echo 2020 | sudo -S -p "" "$@"; }; K() { bash s.sh python3 kb.py key "$@"; }
for i in 1 2; do S python3 mouse.py 32 416; sleep 3; K esc; sleep "${1:-38}"; done
S python3 mouse.py 32 416; sleep 3; K type:p9test enter; sleep 8; bash luks.sh wins; lsblk -o NAME,LABEL,MOUNTPOINT | grep P9
