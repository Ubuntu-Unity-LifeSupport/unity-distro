#!/bin/bash
# p2.sh - target, session of mike, UNITY-20261225-006, rows P2 and P3: window A stays on us, window B is switched to ru; five times back and forth with Alt+Tab, one letter typed each time
cd /home/mike/p4 || exit 1
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
k() { python3 kb.py key "$@"; }
B=org.gnome.desktop.input-sources
act() { python3 kb.py wins | grep "^\*"; }
st() { echo "   $1: active $(act); current $(gsettings get $B current); $(python3 kb.py group); A1='$(cat pw-A-1.txt)' B1='$(cat pw-B-1.txt)'"; }
old=$(gsettings get $B sources); echo "$(date -u +%T) group-per-window $(gsettings get org.gnome.libgnomekbd.desktop group-per-window), default-group $(gsettings get org.gnome.libgnomekbd.desktop default-group); sources before: $old"
gsettings set $B sources "[('xkb', 'us'), ('xkb', 'ru')]"; gsettings set $B current 0; sleep 1
timeout 90 gdbus monitor --session --dest com.canonical.Unity.WindowStack > p2-bus.txt 2>&1 &
python3 entrywin.py A 300 & a=$!; sleep 3; k type:q; sleep 0.5; st "A opened"
python3 entrywin.py B 700 & b=$!; sleep 3; st "B opened"; k super+space; sleep 1; k type:q; sleep 0.5; st "B switched to ru"
for i in 1 2 3 4 5; do k alt+tab; sleep 1; k type:w; sleep 0.4; st "$i to A"; k alt+tab; sleep 1; k type:w; sleep 0.4; st "$i to B"; done
kill $a $b; sleep 1
grep -c FocusedWindowChanged p2-bus.txt; tail -4 p2-bus.txt | cut -c1-200
gsettings set $B current 0; gsettings set $B sources "$old"; gsettings get $B sources
echo "end p2"
