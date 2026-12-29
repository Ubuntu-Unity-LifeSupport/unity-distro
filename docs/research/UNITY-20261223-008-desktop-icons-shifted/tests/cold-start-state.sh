#!/bin/bash
# cold.sh TAG - target, as mike over ssh, after a cold start with autologin of
# mike: is the wallpaper there, where did nemo store the icons, in which order
# did compiz, the panel service and nemo-desktop start, and when was the work
# area set; reading only
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
me=$(gnudate +%s)
for i in $(seq 1 150); do pgrep -u mike -x nemo-desktop > /dev/null && break; sleep 1; done; sleep "${2:-14}"
r=$(xprop -root | grep -c "^_XROOTPMAP_ID")
echo "$1: up $(cut -d' ' -f1 /proc/uptime) s; $(dpkg-query -W -f '${Version}' unity-session); root pixmap $([ "$r" -gt 0 ] && echo yes || echo NO)"
b=$(awk '/btime/{print $2}' /proc/stat)
u=$(pgrep -u mike -f "unity-settings-daemon/unity-settings-daemon" | head -1)
awk -v b="$b" -v m="$me" '{d = m - (b + $22 / 100); if (d < 0) printf "  NOTE: this ssh session is %.0f s older than the login\n", -d}' "/proc/$u/stat"
f=~/p4/nemo/boot-$(cut -c1-8 /proc/sys/kernel/random/boot_id).txt
{
  for x in unity-settings-daemon compiz unity-panel-service nemo-desktop; do
    p=$(pgrep -u mike -f "^[^ ]*/$x|^$x" | head -1)
    [ -n "$p" ] && awk -v n="$x" -v b="$b" '{printf "%.3f START %s\n", b + $22 / 100, n}' "/proc/$p/stat"
  done
  [ -s "$f" ] && cat "$f"
} | sort -n | python3 -c '
import sys
t0 = None
for l in sys.stdin:
    p = l.split(None, 1)
    try: t = float(p[0])
    except (ValueError, IndexError): continue
    t0 = t0 or t
    print("  %+7.3f %s" % (t - t0, p[1].strip()))'
cd ~/"Рабочий стол" && for x in значок-1.txt значок-2.txt значок-8.txt; do [ -e "$x" ] && echo "  $x $(gio info -a "metadata::*" "$x" | sed -n 's/.*nemo-icon-position: //p;s/.*position-timestamp: /at /p' | tr '\n' ' ')"; done
