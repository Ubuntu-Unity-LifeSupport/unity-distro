#!/bin/bash
# secure.sh on|click N - target: xterm's own "Secure Keyboard" by its menu (Ctrl and the left button, item at 675,295); then clicks on the icon of Pluma, one by one, with what is there after each
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8
case $1 in
on) (bash s.sh python3 kb.py key down:ctrl sleep:3.5 up:ctrl &); sleep 0.3; S python3 press.py 700 250 4000 0,1 -10,20 -20,40 -25,45 -25,45 -25,45; sleep 1; echo "keyboard held by xterm: $(bash s.sh python3 grab.py)";;
click) for i in $(seq "$2"); do c=$(ps -C compiz -o pid= | tr -d ' '); S python3 press.py 32 416 80; sleep 3; d=$(ps -C compiz -o pid= | tr -d ' '); echo "$(date -u +%T) click $i: compiz $c -> $d; active $(bash s.sh python3 kb.py wins | grep '^\*'); keyboard held $(bash s.sh python3 grab.py)"; [ "$c" = "$d" ] || { echo "COMPIZ ENDED"; break; }; done; ls -l --time-style=+%F_%T /var/crash | grep compiz;;
esac
