#!/bin/bash
# gt.sh TAG - test machine, as mike, session open and unlocked (UNITY-20261225-003): does the drawn layout icon follow
# the GTK theme? Panel screenshots TAG-N.png and the indicator's PID after each step:
#   0 start (default dark)        1 GTK theme alone to Yaru (light)     2 icon theme to Yaru-purple as well
#   3 GTK theme alone back to dark 4 icon theme back (default again)   4a, 4b icon theme alone to light and back
#   5 the session's own switch: the appearance indicator's first menu row "Switch theme", by keys (Alt+F10, Down, Enter)
#   6 the same switch again (back)
# Restores both theme keys at the end whatever the switch left.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority
I=org.gnome.desktop.interface; cd /home/mike/p3
st() { gnome-screenshot -f $TAG-$1.png 2>/dev/null; echo "  $1 $2: gtk $(gsettings get $I gtk-theme) icons $(gsettings get $I icon-theme) scheme $(gsettings get $I color-scheme); indicator pid $(pidof indicator-keyboard-service); $(python3 kdump.py 2>/dev/null | head -1 | grep -o 'icon: .*' | cut -c1-60)"; }
TAG=$1; echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-keyboard) pid $(pidof indicator-keyboard-service), deleted mappings $(grep indicator-keyboard-service /proc/$(pidof indicator-keyboard-service)/maps | grep -c deleted); $(date -u +%FT%TZ)"
S0=$(gsettings get $I color-scheme)
st 0 "start"
gsettings set $I gtk-theme Yaru; sleep 4; st 1 "GTK theme alone to light"
gsettings set $I icon-theme Yaru-purple; sleep 4; st 2 "icon theme to light as well"
gsettings reset $I gtk-theme; sleep 4; st 3 "GTK theme alone back to dark"
gsettings reset $I icon-theme; sleep 4; st 4 "icon theme back"
gsettings set $I icon-theme Yaru-purple; sleep 4; st 4a "icon theme alone to light"
gsettings reset $I icon-theme; sleep 4; st 4b "icon theme alone back"
python3 kb.py key alt+f10 sleep:1.0 down sleep:0.5 enter sleep:5; st 5 "the session's own switch"
python3 kb.py key alt+f10 sleep:1.0 down sleep:0.5 enter sleep:5; st 6 "the session's own switch again"
gsettings reset $I gtk-theme; gsettings reset $I icon-theme; gsettings set $I color-scheme "${S0//\'/}"; sleep 3
echo "  restored: gtk $(gsettings get $I gtk-theme) icons $(gsettings get $I icon-theme) scheme $(gsettings get $I color-scheme)"
