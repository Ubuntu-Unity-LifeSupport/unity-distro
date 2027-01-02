#!/bin/bash
# tip.sh above|self TRIES DELAY... - guest: the pointer comes to an icon of the launcher and stays; DELAY s later a program closes: the one ABOVE it (XTerm, icon at 416, pointer on the calculator at 475), or the one under the pointer itself
# times are of this machine, seconds with fraction; stops at the first end of compiz
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED: another row runs"; exit 1; }
t() { python3 -c 'import time; print("%.3f" % time.time())'; }
M=$1; N=$2; shift 2
echo "$(date -u +%FT%TZ) $(dpkg-query -W -f '${Version}' unity), shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), $M"; n=0
while [ $n -lt $N ]; do for d in "$@"; do n=$((n + 1)); [ $n -gt $N ] && break
  xdotool mousemove 800 600; pidof xterm > /dev/null || { systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY xterm; sleep 2; }
  pidof mate-calc > /dev/null || { systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY mate-calc; sleep 2.5; }
  P=$(pidof compiz); [ $M = above ] && K=$(pidof xterm) || K=$(pidof mate-calc)
  [ $n = 1 ] && gnome-screenshot -f ~/rows/log/tip-$M.png 2>/dev/null
  xdotool mousemove 30 473; xdotool mousemove 32 475; a=$(t); sleep $d; kill $K; b=$(t); sleep 1.5
  if [ "$(pidof compiz)" = "$P" ]; then echo "try $n: pointer $a, closed $b (+$(echo "$b $a" | awk '{printf "%.3f", $1-$2}')): compiz goes on"
  else for i in $(seq 1 200); do gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked --timeout 1 2>/dev/null | grep -q false && break; sleep 0.1; done; c=$(t)
    echo "try $n: pointer $a, closed $b: COMPIZ ENDED ($P); new $(pidof compiz); the shell answers again at $c, $(echo "$c $a" | awk '{printf "%.1f", $1-$2}') s after the pointer came; other program still there: mate-calc $(pidof mate-calc | wc -w), xterm $(pidof xterm | wc -w)"
    sleep 4; gnome-screenshot -f ~/rows/log/tip-$M-after.png 2>/dev/null; ls -la --time-style=full-iso /var/crash | grep compiz; break 2; fi
done; done
xdotool mousemove 800 600; for k in $(pidof xterm) $(pidof mate-calc); do kill $k; done; echo TIP-END
