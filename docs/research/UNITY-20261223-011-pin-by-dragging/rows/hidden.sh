#!/bin/bash
# hidden.sh - guest: the launcher hides by itself; a marked desktop file and a text file are dragged from the desktop to the very edge of the screen and held there. Is the launcher out (bright pixels at its place), is it pinned
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
S=com.canonical.Unity.Launcher; L=~/rows/log/hidden; mkdir -p $L; B="$(gsettings get $S favorites)"
K="org.compiz.unityshell:/org/compiz/profiles/unity/plugins/unityshell/ launcher-hide-mode"; O=$(gsettings get $K)
out() { python3 - <<'P'
import gi; gi.require_version('Gdk','3.0')
from gi.repository import Gdk
Gdk.init([]); p=Gdk.pixbuf_get_from_window(Gdk.get_default_root_window(),8,95,48,110); b=p.get_pixels(); n=p.get_n_channels(); r=p.get_rowstride()
d=sum(max(b[y*r+x*n:y*r+x*n+3])>190 for y in range(110) for x in range(48)); print('yes' if d>400 else 'no', end='')
P
}
echo "$(date -u +%T) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), hide mode was $O"; gsettings set $K 1; xdotool mousemove 800 600; sleep 3; echo "launcher out at rest: $(out)"
for c in "marked 120 192" "text 120 293" "marked2 120 192"; do set -- $c; xdotool mousemove $2 $3; sleep 0.5; xdotool mousedown 1; sleep 0.3
  for i in $(seq 1 25); do xdotool mousemove $(($2 - $2 * i / 25)) $(($3 + (250 - $3) * i / 25)); sleep 0.04; [ $i = 8 ] && m=$(out); done
  for i in $(seq 1 10); do xdotool mousemove 0 $((250 + i % 2)); sleep 0.2; done; e=$(out); gnome-screenshot -f $L/$1.png 2>/dev/null
  for i in $(seq 1 10); do xdotool mousemove 0 $((250 + i % 2)); sleep 0.2; done; f=$(out); xdotool mouseup 1; sleep 1.5
  a="$(gsettings get $S favorites)"; echo "$1: out on the way $m, at the edge after 2 s $e, after 4 s $f; pinned: $([ "$a" = "$B" ] && echo no || echo yes)"
  xdotool mousemove 800 600 click 1; sleep 3; echo "   out 3 s after the pointer has gone: $(out)"; gsettings set $S favorites "$B"; sleep 1.5
done
gsettings set $K $O; sleep 1; echo "hide mode $(gsettings get $K); $(bash ~/rows/alive.sh); crash files: $(ls /var/crash | tr '\n' ' ')"
