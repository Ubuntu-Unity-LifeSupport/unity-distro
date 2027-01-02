#!/bin/bash
# raise.sh - target: rows of UNITY-20270102-011, the question behind a maximized window, minimized, on another workspace; then the press on the drive's icon; the top window and the focus
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; P() { S python3 mouse.py 32 $1; sleep 3; }
X() { bash s.sh xprop "$@"; }
T() { Q=""; for x in $(X -root _NET_CLIENT_LIST_STACKING | grep -o "0x[0-9a-f]*"); do c=$(X -id $x WM_CLASS); case "$c" in *'"compiz"'*) Q=$x; t=question;; *'"nemo"'*) t=nemo;; *nemo-desktop*) t=desktop;; *) continue;; esac; o="$o $t"; done
 echo "$(date -u +%T) $1: stack$o; active $(X -root _NET_ACTIVE_WINDOW | grep -o "0x[0-9a-f]*"), question $Q $([ -n "$Q" ] && X -id $Q _NET_WM_NAME _NET_WM_STATE | sed 's/.*= //' | paste -sd'|'), viewport $(X -root _NET_DESKTOP_VIEWPORT | sed 's/.*= //')"; o=""; }
N() { (bash s.sh nemo /home/mike > /dev/null 2>&1 &); sleep 4; K ctrl+super+up sleep:1; }
echo "== A behind a maximized window"; P 416; T asked; N; T covered; sleep 5; P 534; T "pressed after about 10 s"; K type:abc sleep:0.5; P 534; T "pressed while in front"
echo "== B covered again, one minute"; P 475; T "nemo in front"; sleep 60; P 534; T "pressed"
echo "== C minimized"; bash s.sh xdotool windowminimize $Q 2>/dev/null || K ctrl+super+down; sleep 2; T minimized; P 534; T pressed
