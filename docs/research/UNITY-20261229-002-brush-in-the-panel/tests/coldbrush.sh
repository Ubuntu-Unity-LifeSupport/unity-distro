# coldbrush.sh - target, over ssh as mike, after a cold start: does the brush come without the Delay line, and when
cd ~/p4; U='app-unity\x2dindicator\x2dappearance@autostart.service'
until ps -C unity-panel-serv -o pid= > /dev/null; do sleep 1; done; a=$(cut -d. -f1 /proc/uptime)
XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu bash s.sh python3 - $a <<'P'
import sys,time; sys.path.insert(0,'/home/mike/p4'); import brush
t=time.time(); up=lambda: float(open('/proc/uptime').read().split()[0])
while time.time()-t<150:
    r=(brush.item(),brush.panel())
    if r==('Active','shown'): print('  SHOWN at %.0f s after the boot (panel service seen at %s s)'%(up(),sys.argv[1])); break
    time.sleep(1)
else: print('  NOT SHOWN within 150 s:',r)
time.sleep(25); print('  25 s later:',brush.item(),brush.panel())
P
echo "  unit: $(systemctl --user show "$U" -p ActiveState -p NRestarts -p ExecMainStartTimestampMonotonic | tr '\n' ' '); delay lines in the user's file: $(grep -c Delay ~/.config/autostart/unity-indicator-appearance.desktop); io $(head -1 /proc/pressure/io | cut -d' ' -f2,3)"
