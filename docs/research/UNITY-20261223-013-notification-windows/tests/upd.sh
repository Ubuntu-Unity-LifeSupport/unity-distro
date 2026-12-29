#!/bin/bash
# upd.sh - target: the message updated five times a second; five times "Отмена", five times the cross, one click each
S() { echo 2020 | sudo -S -p "" "$@"; }
for n in 1 2 3 4 5 6 7 8 9 10; do bash ~/p4/r13.sh update 9; sleep 3; if [ $n -le 5 ]; then S python3 ~/p4/mouse.py 1012 280; w=button; else S python3 ~/p4/mouse.py 1250 218; w=cross; fi; sleep 5
  echo "$n $w: $(grep -v "number\|sent" ~/p4/r13-update.txt | xargs)"; done
bash ~/p4/r13.sh resident 25; sleep 2; S python3 ~/p4/mouse.py 1012 280; sleep 1
