#!/bin/bash
# crit.sh open|away|list|look|kill - target, prototype of the page with G_DEBUG=fatal-criticals: dialog "+" with a program selected (list) or on the page "command", ended by Escape or by another page
export XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
m() { S python3 ~/p4/mouse.py "$1" "$2"; sleep 1; }
case $1 in
start) for q in $(ps -C unity-control-center -o pid=); do kill "$q"; done; sleep 1
  systemd-run --user --collect --quiet --unit=crit12 --setenv=G_DEBUG=fatal-criticals unity-control-center startup; sleep 4; m 295 607 ;;
plus) m 295 607 ;;
click) m "$2" "$3" ;;
away) systemd-run --user --collect --quiet unity-control-center sound; sleep 3 ;;
back) systemd-run --user --collect --quiet unity-control-center startup; sleep 3 ;;
look) ps -C unity-control-center -o pid=,lstart=; journalctl --user -u crit12 --no-pager -o cat | grep -i "critical\|warning\|trap\|dumped" | sort | uniq -c ;;
esac
