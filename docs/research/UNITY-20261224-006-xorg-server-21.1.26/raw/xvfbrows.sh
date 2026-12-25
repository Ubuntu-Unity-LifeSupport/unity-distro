#!/bin/bash
# xvfbrows.sh - on target as mike: the installed Xvfb with ordinary clients, the same rows for any version
# (UNITY-20261224-006). A fresh server per block, so that one row cannot influence the next.
export LC_ALL=C; cd ~/x6 || exit 1
echo "xvfb $(dpkg-query -W -f '${Version}' xvfb)"
start() { (Xvfb :91 -screen 0 800x600x24 -screen 1 640x480x24 > xvfb.log 2>&1 &); sleep 2; }
stop() { kill $(pgrep -x Xvfb) 2>/dev/null; sleep 1; }
export DISPLAY=:91
start
echo "screens: $(xdpyinfo | awk '/number of screens/{print $4}'); extensions of interest: $(xdpyinfo | grep -cE '^    (XKEYBOARD|XInputExtension|GLX|RANDR|XFIXES|XTEST|X-Resource|Present|XVideo)$')"
echo "layout at start: $(setxkbmap -query | awk '/layout/{print $2}')"
setxkbmap -layout us,de,fr,ru; echo "setxkbmap us,de,fr,ru rc $?; query: $(setxkbmap -query | awk '/layout/{print $2}'); group names in the dump: $(xkbcomp -w0 :91 - 2>/dev/null | grep -c 'name\[group')"
setxkbmap -layout gb; echo "setxkbmap gb rc $?; query: $(setxkbmap -query | awk '/layout/{print $2}'); group names: $(xkbcomp -w0 :91 - 2>/dev/null | grep -c 'name\[group')"
stop; start
xkbcomp -w0 :91 v1.xkb 2>/dev/null; xkbcomp -w0 v1.xkb :91 2>/dev/null; echo "xkbcomp dump and load rc $?; then setxkbmap us,de,fr,ru: rc $(setxkbmap -layout us,de,fr,ru; echo $?), query $(setxkbmap -query | awk '/layout/{print $2}'), group names $(xkbcomp -w0 :91 - 2>/dev/null | grep -c 'name\[group')"
echo "glx: $(glxinfo -B 2>&1 | grep -E 'OpenGL renderer' | cut -c1-60)"
( timeout 8 glxgears > xvfb-gears.txt 2>&1 & ); sleep 9; echo "glxgears: $(grep -c 'frames in' xvfb-gears.txt) fps lines"
echo "xinput devices: $(xinput list --short | wc -l); xrestop client lines: $(xrestop -b -m 1 2>/dev/null | grep -c '^[0-9]')"
xdotool mousemove 100 100 2>/dev/null; echo "xdotool pointer: $(xdotool getmouselocation 2>/dev/null | cut -d' ' -f1-3)"
stop; echo "Xvfb left: $(pgrep -x Xvfb | wc -l); (EE) in its log: $(grep -c '(EE)' xvfb.log)"
