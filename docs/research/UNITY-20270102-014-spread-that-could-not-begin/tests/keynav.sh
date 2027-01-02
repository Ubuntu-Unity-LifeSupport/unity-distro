#!/bin/bash
# keynav.sh N - target: Pluma with two windows is active; the launcher by keyboard (Alt+F1, Down to Pluma's icon, Enter), N times; is the spread open (it holds the keyboard); Esc closes it
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; K esc sleep:1.5
r=""; for i in $(seq "$1"); do K alt+f1 sleep:1 down sleep:0.2 down sleep:0.2 down sleep:0.2 down sleep:0.2 down sleep:0.2 down sleep:0.5 enter sleep:2; g=$(bash s.sh python3 grab.py); r="$r$g"; [ "$g" = 1 ] && K esc sleep:1.5; done
echo "$(date -u +%T) keyboard held after Enter: $r; active $(bash s.sh python3 kb.py wins | grep '^\*'); compiz $(ps -C compiz -o pid= | tr -d ' ')"
