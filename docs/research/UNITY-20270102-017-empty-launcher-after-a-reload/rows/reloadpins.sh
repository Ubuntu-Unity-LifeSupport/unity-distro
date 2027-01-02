#!/bin/bash
# reloadpins.sh N - guest: the shell is loaded again N times (profile unity-lowgfx, unity, ...); how many pinned icons does the launcher show after each (by Unity's introspection if it answers, else by the picture)
X=$(tr "\0" "\n" < /proc/$(pidof compiz)/environ | grep -E "^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)="); export $X LC_ALL=C; L=~/rows/log/more
st() { journalctl -b --no-pager | grep -c "Starting plugin: unityshell"; }
pins() { gsettings get com.canonical.Unity.Launcher favorites | tr "," "\n" | grep -c "application://"; }
icons() { python3 - <<'P'
import gi; gi.require_version('Gdk','3.0')
from gi.repository import Gdk
Gdk.init([]); p=Gdk.pixbuf_get_from_window(Gdk.get_default_root_window(),8,92,48,640); b=p.get_pixels(); n=p.get_n_channels(); r=p.get_rowstride(); c=0
for k in range(10):
    y0=3+59*k; v=[max(b[y*r+x*n:y*r+x*n+3]) for y in range(y0,y0+50,2) for x in range(0,48,2)]
    m=sum(v)/len(v); c+= (sum(abs(a-m) for a in v)/len(v))>14
print(c)
P
}
P=$(find /usr/lib/x86_64-linux-gnu/unity -name compiz-config-profile-setter); xdotool mousemove 800 600; sleep 1
echo "$(date -u +%T) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), compiz $(pidof compiz), starts $(st): icons at places 2 to 11: $(icons), programs in the setting $(pins)"
for i in $(seq 1 $1); do [ $((i % 2)) = 1 ] && q=unity-lowgfx || q=unity; bash ~/rows/sess.sh $P $q > /dev/null 2>&1; sleep 20; gnome-screenshot -f $L/reload-$i.png 2>/dev/null; echo "after $q: compiz $(pidof compiz), starts $(st): icons $(icons), in the setting $(pins)"; done
