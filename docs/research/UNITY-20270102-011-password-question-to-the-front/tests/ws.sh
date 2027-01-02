#!/bin/bash
# ws.sh on|back|off - target: the question on another workspace (two switched on for the row), the press on the icon
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; P() { S python3 mouse.py 32 $1; sleep 3; }
X() { bash s.sh xprop "$@"; }
T() { Q=""; for x in $(X -root _NET_CLIENT_LIST_STACKING | grep -o "0x[0-9a-f]*"); do c=$(X -id $x WM_CLASS); case "$c" in *'"compiz"'*) Q=$x; t=question;; *'"nemo"'*) t=nemo;; *nemo-desktop*) t=desktop;; *) continue;; esac; o="$o $t"; done
 echo "$(date -u +%T) $1: stack$o; active $(X -root _NET_ACTIVE_WINDOW | grep -o "0x[0-9a-f]*"), question $Q $([ -n "$Q" ] && X -id $Q _NET_WM_NAME _NET_WM_STATE | sed 's/.*= //' | paste -sd'|'), viewport $(X -root _NET_DESKTOP_VIEWPORT | sed 's/.*= //')"; o=""; }
N() { (bash s.sh nemo /home/mike > /dev/null 2>&1 &); sleep 4; K ctrl+super+up sleep:1; }
G="org.compiz.core:/org/compiz/profiles/unity/plugins/core/"
case $1 in
on) bash s.sh gsettings set $G hsize 2; sleep 3; echo "== D another workspace"; T "before"; K ctrl+alt+right; sleep 3; T "other workspace"; P ${2:-534}; T "pressed there";;
back) K ctrl+alt+left; sleep 2; T back;;
off) bash s.sh gsettings reset $G hsize; sleep 3; T "hsize reset";;
esac
