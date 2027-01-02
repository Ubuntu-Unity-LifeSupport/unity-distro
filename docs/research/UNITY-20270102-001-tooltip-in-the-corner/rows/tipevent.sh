#!/bin/bash
# tipevent.sh LEAD... - guest: XTerm above is closed LEAD s BEFORE the pointer comes to the calculator, so that the slide falls into the tooltip's half second. Pictures of two strips every 30 ms: when did the icon slide, when did a tooltip come, and where
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
run() { systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $1; }
echo "$(date -u +%FT%TZ) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
for l in "$@"; do
  xdotool mousemove 800 600; for k in $(pidof xterm) $(pidof mate-calc); do kill $k; done; sleep 3; run xterm; sleep 3; run mate-calc; sleep 3; a=$(journalctl -b --no-pager | grep -c "Invalid monitor index")
  LEAD=$l python3 - <<'P'
import gi,os,subprocess,time
gi.require_version('Gdk','3.0')
from gi.repository import Gdk
Gdk.init([]); w=Gdk.get_default_root_window()
g=lambda x,y,a,b: Gdk.pixbuf_get_from_window(w,x,y,a,b).get_pixels()
xt=subprocess.run(['pidof','xterm'],capture_output=True,text=True).stdout.split()[0]
mv=lambda x,y: subprocess.run(['xdotool','mousemove',str(x),str(y)])
areas={'icons':(10,450,40,50),'corner':(50,0,130,12),'beside':(80,400,120,100)}
os.kill(int(xt),15); tk=time.time(); time.sleep(float(os.environ['LEAD'])); mv(30,473); mv(32,475); t0=time.time(); base={k:g(*v) for k,v in areas.items()}; first={}
while time.time()-t0<1.6:
    for k,v in areas.items():
        if k not in first and g(*v)!=base[k]: first[k]=time.time()-t0
    time.sleep(0.01)
print('closed %.3f s before the pointer stood; first change after that: %s'%(t0-tk,', '.join('%s %s'%(k,'%.2f'%first[k] if k in first else 'none') for k in areas)))
P
  echo "   index -1 in the journal: $(($(journalctl -b --no-pager | grep -c 'Invalid monitor index') - a)); $(bash ~/rows/alive.sh)"
done
xdotool mousemove 800 600; for k in $(pidof xterm) $(pidof mate-calc); do kill $k; done
