#!/bin/bash
# spr.sh prep|closing|gone|keys|filter - target: rows of UNITY-20270102-014. Pluma (two windows) at 32,416 and xterm (three windows) at 32,475; "open" is: the spread holds the keyboard
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; g() { bash s.sh python3 grab.py; }; P() { S python3 press.py 32 $1 80; sleep 1.3; }
X() { (bash s.sh xterm -geometry 50x12+$1+$2 > /dev/null 2>&1 &); }; C() { ps -C compiz -o pid= | tr -d ' '; }; off() { [ "$(g)" = 1 ] && K esc sleep:1.3; }
echo "== $1 $(date -u +%T) plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8) compiz $(C)"
case $1 in
prep) bash prep.sh | head -1; X 700 420; sleep 1; X 200 500; sleep 3;;
closing) for t in 416 475; do r=""; for i in $(seq 10); do off; P 416; a=$(g); [ "$a" = 1 ] || { P 416; a=$(g); }; S python3 two.py 32 416 "${2:-100}" 32 $t; sleep 1.5; r="$r $a>$(g)"; done; echo "spread of Pluma open, clicked to close, ${2:-100} ms later clicked on the icon at $t (open before > after): $r"; done; off;;
gone) r=""; for i in $(seq 10); do off; n=$(ps -C xterm -o pid= | wc -l); while [ $n -lt 3 ]; do X $((n*150+200)) 300; n=$((n+1)); sleep 1; done; sleep 1; P 475; [ "$(g)" = 1 ] || P 475; a=$(g); p=$(ps -C xterm -o pid= | tail -1); K esc; kill $p; sleep 1.5; r="$r $a>$(g)"; done; echo "spread of xterm left by Esc, one of its windows ended at once: $r";;
keys) off; P 416; off; for k in ctrl+super+w super+w; do r=""; for i in 1 2 3 4 5; do K $k sleep:1.3; r="$r$(g)"; off; done; echo "$k: open $r"; done;;
filter) off; P 475; [ "$(g)" = 1 ] || P 475; a=$(g); K type:zzz sleep:1; b=$(g); K backspace backspace backspace sleep:1; K type:mike sleep:1; K esc sleep:1; c=$(g); K esc sleep:1; echo "filter: open $a, with zzz $b, after one Esc $c, after the second $(g)";;
esac
echo "compiz now $(C); crash files: $(ls /var/crash | grep -c compiz)"
