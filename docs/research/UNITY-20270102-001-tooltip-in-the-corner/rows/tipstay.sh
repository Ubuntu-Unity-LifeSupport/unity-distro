#!/bin/bash
# tipstay.sh SECONDS... - guest: as tiplook.sh close, then the pointer stays; is the tooltip in the corner still there after so many seconds (share of dark pixels at 50..180,0..12)
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
run() { systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $1; }
dark() { python3 - <<'P'
import gi; gi.require_version('Gdk','3.0')
from gi.repository import Gdk
Gdk.init([]); p=Gdk.pixbuf_get_from_window(Gdk.get_default_root_window(),50,0,130,12); b=p.get_pixels(); n=p.get_n_channels(); r=p.get_rowstride()
d=sum(max(b[y*r+x*n:y*r+x*n+3])<70 for y in range(12) for x in range(130)); print('%.2f'%(d/1560))
P
}
xdotool mousemove 800 600; for k in $(pidof xterm) $(pidof mate-calc); do kill $k; done; sleep 3; run xterm; sleep 3; run mate-calc; sleep 3; echo "before: dark $(dark)"
xdotool mousemove 30 473; sleep 0.05; xdotool mousemove 32 475; sleep 0.1; kill $(pidof xterm); s=0
for t in "$@"; do sleep $(echo "$t $s" | awk '{print $1-$2}'); s=$t; echo "after $t s: dark $(dark)"; done
xdotool mousemove 800 600; sleep 1; echo "pointer away: dark $(dark)"; kill $(pidof mate-calc)
