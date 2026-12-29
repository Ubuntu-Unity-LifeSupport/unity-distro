#!/bin/bash
# late.sh TAG none SECONDS - target, as mike over ssh (UNITY-20261223-008,
# row 2): one login of mike by autologin in which the work area comes late.
#   none: compiz starts SECONDS later (drop-in for unity7.service, removed at
#         the end), so there is no work area at all until then
# The work area is followed (reading only), the starts are noted. Pictures are
# taken from outside.
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
mkdir -p ~/p4/nemo; f=~/p4/nemo/late-$1.txt
d=~/.config/systemd/user/unity7.service.d
S systemctl stop lightdm; sleep 3
if [ "$2" = none ]; then
  mkdir -p "$d"; printf '[Service]\nExecStartPre=/bin/sleep %s\nTimeoutStartSec=300\n' "$3" > "$d/99-test-late.conf"
  systemctl --user daemon-reload
fi
S systemctl start lightdm
for i in $(seq 1 200); do timeout 2 xprop -root _NET_SUPPORTED > /dev/null 2>&1 && break; sleep 0.1; done
nohup python3 ~/p4/areawatch.py $(($3 + 60)) > "$f" 2>&1 < /dev/null &
sleep $(($3 + 25))
b=$(awk '/btime/{print $2}' /proc/stat)
{
  for x in unity-settings-daemon compiz nemo-desktop; do
    p=$(pgrep -u mike -f "^[^ ]*/$x|^$x" | head -1)
    [ -n "$p" ] && awk -v n="$x" -v b="$b" '{printf "%.3f START %s\n", b + $22 / 100, n}' "/proc/$p/stat"
  done
  cat "$f"
} | sort -n | python3 -c '
import sys
t0 = None
for l in sys.stdin:
    p = l.split(None, 1)
    try: t = float(p[0])
    except (ValueError, IndexError): continue
    t0 = t0 or t
    print("  %+7.3f %s" % (t - t0, p[1].strip()))'
rm -f "$d/99-test-late.conf"; rmdir "$d" 2>/dev/null; systemctl --user daemon-reload
