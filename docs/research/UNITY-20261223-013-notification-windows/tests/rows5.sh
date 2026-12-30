#!/bin/bash
# rows5.sh a|b|... - target: rows of more5.py on the installed package, notify-osd started anew for each
S() { echo 2020 | sudo -S -p "" "$@"; }
export XDG_RUNTIME_DIR=/run/user/1000
fresh() { systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 2; }
go() { (nohup bash ~/p4/s.sh python3 ~/p4/more5.py "$1" "$2" > ~/p4/m5.txt 2>&1 < /dev/null &); }
m() { S python3 ~/p4/mouse.py "$1" "$2"; }
case $1 in
height) echo "== text of 1 to 4 lines in turn, five updates a second: one click on a button, then one on the cross, three times each"
  for n in 1 2 3; do fresh; go height 9; sleep 4; m 1012 "$2"; sleep 6; echo "$n button: $(tail -n +2 ~/p4/m5.txt | xargs)"; done
  for n in 1 2 3; do fresh; go height 9; sleep 4; m 1250 218; sleep 6; echo "$n cross: $(tail -n +2 ~/p4/m5.txt | xargs)"; done ;;
below) echo "== a message below one whose text changes, three times"; for n in 1 2 3; do fresh; go below 9; sleep 4; m 1012 "$2"; sleep 6; echo "$n: $(tail -n +2 ~/p4/m5.txt | xargs)"; done ;;
show) fresh; go "$2" "$3"; sleep "$4" ;;
foreign|limit) echo "== $1"; fresh; go "$1" 12; sleep 24; cat ~/p4/m5.txt ;;
esac
