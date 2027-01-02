#!/bin/bash
# live-brush.sh - target: new login with the published brush; windows first and icons second, back to Yaru; killed by the tester; failed units
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
echo 2020 | sudo -S -p "" systemctl restart lightdm; sleep 75
st() { bash s.sh python3 -W ignore -c "
import sys,time; sys.path.insert(0,'/home/mike/p4'); import brush
t=time.time(); r=None
while time.time()-t<15:
    r=(brush.item(),brush.panel())
    if r==('Active','shown'): break
    time.sleep(.2)
print('   ',*r,'after %.1f s'%(time.time()-t))"; }
b() { ps -eo pid=,args= | grep "[u]nity-indicator-appearance" | grep -v ld-linux | awk '{print $1}' | tr '\n' ' '; }
g() { bash s.sh gsettings "$@"; }
date -u +%FT%TZ; echo "new login: program $(b)"; st
I=org.gnome.desktop.interface; W=org.gnome.desktop.wm.preferences
g set $I gtk-theme Adwaita; g set $I icon-theme Humanity; sleep 3; echo "other look:"; bash s.sh python3 -W ignore -c "
import sys; sys.path.insert(0,'/home/mike/p4'); import brush; print('   ',brush.item(),brush.panel())"
g reset $I gtk-theme; sleep 1; g reset $I icon-theme; echo "back, windows first, icons second:"; st
p=$(b); kill -KILL $p; sleep 3; echo "killed by the tester: was $p now $(b)"; st
echo "themes: $(g get $I gtk-theme) $(g get $I icon-theme) $(g get $W theme); failed units: $(systemctl --user --failed --no-legend | wc -l)"
