#!/bin/bash
# p5b.sh - target, session of mike, UNITY-20261225-006, row P5 again: two windows of one program, each given its own layout first; then back and forth three times
cd /home/mike/p4 || exit 1
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
k() { python3 kb.py key "$@"; }
B=org.gnome.desktop.input-sources
st() { echo "   $1: active $(python3 kb.py wins | grep "^\*"); current $(gsettings get $B current | cut -d' ' -f2); C1='$(cat pw-C-1.txt)' C2='$(cat pw-C-2.txt)'"; }
old=$(gsettings get $B sources)
gsettings set $B sources "[('xkb', 'us'), ('xkb', 'ru')]"; gsettings set $B current 0; sleep 1
python3 entrywin.py C 300 2 & c=$!; sleep 3; k super+space; sleep 1; k type:q; sleep 0.4; st "C2 set to ru"
k alt+grave; sleep 1.5; k super+space; sleep 1; k type:q; sleep 0.4; st "C1 set to us"
for i in 1 2 3; do k alt+grave; sleep 1.5; k type:w; sleep 0.4; st "$i"; k alt+grave; sleep 1.5; k type:w; sleep 0.4; st "$i"; done
kill $c; gsettings set $B current 0; gsettings set $B sources "$old"
echo "end p5b"
