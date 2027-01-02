#!/bin/bash
# more.sh - target: Pluma (2 windows, 32,416) and xterm (3, 32,475): from one spread to the other's; a new window while the spread is open; presses of 400 ms; Alt+Tab
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; g() { bash s.sh python3 grab.py; }; P() { S python3 press.py 32 $1 ${2:-80}; sleep 1.5; }
off() { [ "$(g)" = 1 ] && K esc sleep:1.3; }; act() { bash s.sh python3 kb.py wins | grep '^\*' | cut -c1-20; }
echo "plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8) compiz $(ps -C compiz -o pid= | tr -d ' ')"
r=""; for i in 1 2 3 4 5; do off; P 416; [ "$(g)" = 1 ] || P 416; a=$(g); P 475; b=$(g); K esc sleep:1.3; r="$r $a>$b>$(g)/$(act | tr -d ' ')"; done; echo "Pluma's spread, click on xterm, Esc: $r"
off; P 416; [ "$(g)" = 1 ] || P 416; a=$(g); (bash s.sh pluma --new-window >/dev/null 2>&1 &); sleep 4; b=$(g); K esc sleep:1.3; echo "new window of Pluma while its spread is open: $a>$b, after Esc $(g); windows of Pluma $(bash s.sh python3 kb.py wins | grep -c Pluma)"
off; P 416 400; [ "$(g)" = 1 ] || P 416 400; r="$(g)"; for i in 1 2 3 4; do P 416 400; r="$r$(g)"; done; echo "presses of 400 ms: $r"; off
r=""; for i in 1 2 3 4; do K down:alt sleep:0.3 tab sleep:0.6 up:alt sleep:1; r="$r $(act | tr -d ' ')"; done; echo "Alt+Tab: $r"
echo "compiz $(ps -C compiz -o pid= | tr -d ' ')"; ls -l --time-style=+%T /var/crash | grep compiz
