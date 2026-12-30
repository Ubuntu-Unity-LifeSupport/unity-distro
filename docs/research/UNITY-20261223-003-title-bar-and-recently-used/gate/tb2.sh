#!/bin/bash
# tb2.sh NAME - guest: menus hidden, renamed, widened in place; a window closed while title and menus change places
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu GDK_BACKEND=x11
P=$(pgrep -u mike -x compiz); export $(tr '\0' '\n' < /proc/$P/environ | grep -E '^(DISPLAY|XAUTHORITY|GTK_MODULES|UBUNTU_MENUPROXY)=')
D=~/p1/tb/$1; mkdir -p $D; rm -f $D/*; exec > $D/log.txt 2>&1; date -u +'== %F %T'; dpkg-query -W unity; gsettings get org.gnome.desktop.interface gtk-theme; echo "compiz $P"
s() { python3 ~/p1/grab.py $D/$1.png; }
gsettings set com.canonical.Unity integrated-menus true; gsettings set com.canonical.Unity always-show-menus true; sleep 1; xdotool mousemove 650 700
start() { F=$(mktemp -u); mkfifo $F; python3 ~/p1/bar2.py < $F 2>/dev/null & exec 5> $F; rm $F; W=; for i in $(seq 1 60); do W=$(xdotool search --name "CENTERED TITLE" 2>/dev/null | tail -1); [ -n "$W" ] && break; sleep 0.3; done; xdotool windowmove $W 200 250 windowactivate $W; sleep 3; }
start; s 1-six; n=2; for k in hide show rename widen; do echo $k >&5; sleep 1.5; s $n-$k; n=$((n+1)); done; echo close >&5; sleep 1; exec 5>&-
gsettings set com.canonical.Unity always-show-menus false; sleep 1
for d in 0.05 0.1 0.2; do start; xdotool mousemove 330 264; sleep $d; echo close >&5; sleep 1; exec 5>&-; xdotool mousemove 650 700; echo "closed $d s after the pointer came: compiz $(pgrep -u mike -x compiz)"; done
gsettings reset com.canonical.Unity integrated-menus; gsettings reset com.canonical.Unity always-show-menus; echo "== end $(date -u +%T)"
