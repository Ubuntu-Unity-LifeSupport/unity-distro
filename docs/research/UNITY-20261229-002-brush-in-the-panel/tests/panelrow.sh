#!/bin/bash
# panelrow.sh - target, over ssh as mike, unity-indicator-appearance 1.2build1+unity1: the panel service restarted, the shell started anew; is the brush there again, and how soon
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
st() { bash s.sh python3 -W ignore -c "
import sys,time; sys.path.insert(0,'/home/mike/p4'); import brush
t=time.time(); r=None
while time.time()-t<40:
    r=(brush.item(),brush.panel())
    if r==('Active','shown'): break
    time.sleep(.2)
print('   ',*r,'after %.1f s'%(time.time()-t))"; }
p() { ps -C "$1" -o pid= | tr -d ' \n'; }
b() { ps -eo pid=,args= | grep "[u]nity-indicator-appearance" | grep -v ld-linux | awk '{print $1}' | tr '\n' ' '; }
dpkg-query -W unity-indicator-appearance; echo "before: panel service $(p unity-panel-serv), compiz $(p compiz), brush $(b)"; st
for r in 1 2; do systemctl --user restart unity-panel-service.service; sleep 1; echo "panel service restarted: now $(p unity-panel-serv), brush $(b)"; st; sleep 5; done
systemctl --user restart unity7.service; sleep 2; echo "shell restarted: compiz $(p compiz), panel service $(p unity-panel-serv), brush $(b)"; st; sleep 15; echo "15 s later:"; st
echo "failed units: $(systemctl --user --failed --no-legend | wc -l)"
