#!/bin/bash
# tb.sh NAME - guest, unlocked session started with the theme to test: menus in the title bar; pictures of the title bar after each step (UNITY-20261223-003 part A)
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu GDK_BACKEND=x11
export $(tr '\0' '\n' < /proc/$(pgrep -u mike -x compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY)=')
D=~/p1/tb/$1; mkdir -p $D; rm -f $D/*.png $D/log.txt; exec > $D/log.txt 2>&1
date -u +'== %F %T'; dpkg-query -W unity; cut -c1-8 /proc/sys/kernel/random/boot_id; gsettings get org.gnome.desktop.interface gtk-theme
cat > ~/p1/grab.py <<'P'
import gi,sys
gi.require_version('Gdk','3.0'); from gi.repository import Gdk
w=Gdk.get_default_root_window(); Gdk.pixbuf_get_from_window(w,195,240,920,60).savev(sys.argv[1],'png',[],[])
P
s() { python3 ~/p1/grab.py $D/$1.png; }
gsettings set org.gnome.desktop.session idle-delay 0
gsettings set com.canonical.Unity integrated-menus true; gsettings set com.canonical.Unity always-show-menus true; sleep 1; xdotool mousemove 650 700
python3 ~/p1/menuapp.py 12 > ~/p1/tb.out 2>&1 & A=$!
for i in $(seq 1 60); do W=$(xdotool search --name "CENTERED TITLE" 2>/dev/null | tail -1); [ -n "$W" ] && break; sleep 0.3; done
xdotool windowmove $W 200 250 windowactivate $W; sleep 3; s 1-always-six-menus
for i in $(seq 1 100); do grep -q narrow ~/p1/tb.out && break; sleep 0.2; done; sleep 1.5; s 2-always-two-menus
gsettings set com.canonical.Unity always-show-menus false; sleep 1.5; xdotool mousemove 650 600; sleep 1.2; s 3-title
xdotool mousemove 330 264; sleep 1.5; s 4-menus-shown; xdotool mousemove 650 600; sleep 1.5; s 5-title-again; xdotool mousemove 330 264; sleep 1.5; s 6-menus-again
xdotool getwindowgeometry $W; cat ~/p1/tb.out; kill $A; gsettings reset com.canonical.Unity integrated-menus; gsettings reset com.canonical.Unity always-show-menus
echo "== end $(date -u +%T)"
