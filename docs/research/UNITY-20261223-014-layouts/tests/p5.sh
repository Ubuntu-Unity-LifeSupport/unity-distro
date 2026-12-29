#!/bin/bash
# p5.sh - target, session of mike, UNITY-20261225-006, rows P5 and P6
cd /home/mike/p4 || exit 1
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
k() { python3 kb.py key "$@"; }
B=org.gnome.desktop.input-sources; G=org.gnome.libgnomekbd.desktop
act() { python3 kb.py wins | grep "^\*"; }
st() { echo "   $1: active $(act); current $(gsettings get $B current | cut -d' ' -f2); $(python3 kb.py group)"; }
old=$(gsettings get $B sources)
gsettings set $B sources "[('xkb', 'us'), ('xkb', 'ru')]"; gsettings set $B current 0; sleep 1
echo "$(date -u +%T) P5: two windows of ONE program, C1 and C2; $(gsettings get $G group-per-window)"
python3 entrywin.py C 300 2 & c=$!; sleep 3; st "both open"; k super+space; sleep 1; k type:q; st "switched to ru here"
k alt+grave; sleep 1.5; k type:q; sleep 0.4; st "the other one"; k alt+grave; sleep 1.5; k type:q; sleep 0.4; st "back"; echo "   C1='$(cat pw-C-1.txt)' C2='$(cat pw-C-2.txt)'"
echo "P5: the Dash from the window with ru"; k super; sleep 2; st "Dash open"; touch p5-dash; sleep 6; k esc sleep:0.3 esc; sleep 1; st "Dash closed"
echo "P5: the desktop"; k super+d; sleep 2; st "desktop shown"; k super+space; sleep 1; st "Super+Space at the desktop"; k super+d; sleep 2; st "windows back"
kill $c; sleep 1
for g in -1 0; do
  echo "P6: default-group $g"; gsettings set $G default-group -- $g 2>/dev/null || gsettings set $G default-group "$g"; gsettings set $B current 0; sleep 0.5
  python3 entrywin.py D 300 & d=$!; sleep 3; k super+space; sleep 1; st "D1 switched to ru"
  python3 entrywin.py E 700 & e=$!; sleep 3; k type:q; sleep 0.4; st "new window E1"; echo "   E1='$(cat pw-E-1.txt)'"; kill $d $e; sleep 1
done
gsettings reset $G default-group; gsettings set $B current 0; gsettings set $B sources "$old"; rm -f p5-dash
echo "end p5"
