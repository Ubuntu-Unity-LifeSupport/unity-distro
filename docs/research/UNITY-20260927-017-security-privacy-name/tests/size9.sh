#!/bin/bash
# size9.sh WxH LANG - target: the screen at this size, System Settings opened in LANG; size of the window, and where the names of the overview stand on the screen
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
O=$(bash s.sh xrandr | awk '/ connected/{print $1; exit}')
bash s.sh xrandr --output "$O" --mode "$1" || exit 1; sleep 5; bash rows14.sh open "$2" >/dev/null; sleep 2
bash s.sh python3 geo9.py
