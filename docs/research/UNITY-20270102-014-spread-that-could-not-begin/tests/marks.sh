#!/bin/bash
# marks.sh on PLUGIN|buttons|max|spread - target: rows after the Verifier's report
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; g() { bash s.sh python3 grab.py; }; n() { bash s.sh python3 kb.py wins | grep -c Pluma; }
echo "== $1 $(date -u +%T) plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
case $1 in
on) cp "$2" p006.so; bash swap.sh on; bash prep.sh | head -1;;
buttons) x() { ps -C xterm -o pid= | wc -l; }; r=""; a=$(x); S python3 mid.py 32 475; sleep 3; echo "control, a plain middle click on xterm: processes $a>$(x)"; for b in 2 3 2 3; do a=$(x); S python3 hold2.py 32 475 $b; sleep 3; r="$r button$b:$a>$(x)"; [ $b = 3 ] && echo "quicklist open (keyboard held): $(g)"; K esc sleep:1; done; echo "left held, other button clicked, xterm processes: $r";;
max) ps -C xterm -o pid= | xargs -r kill; sleep 1; K ctrl+super+up sleep:2; (bash s.sh xterm -geometry 70x18+500+80 > /dev/null 2>&1 &); sleep 2; bash secure.sh on; bash secure.sh click 2;;
spread) ps -C xterm -o pid= | xargs -r kill; sleep 1; bash secure.sh click 2;;
esac
echo "compiz $(ps -C compiz -o pid= | tr -d ' '); crash files $(ls /var/crash | grep -c compiz)"
