#!/bin/bash
# crash.sh - target, as mike: the installed notify-osd ended by SIGSEGV before its first bubble and after one, each time until it is back; then seven
# in a row, each only when it is there again. Its crash reports from this run are this script's.
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
U='app-notify\x2dosd\x2dunity@autostart.service'; G=/sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/app.slice/$U
main() { for q in $(cat "$G/cgroup.procs" 2>/dev/null); do [ "$(cat "/proc/$q/comm")" = notify-osd ] && echo "$q"; done | head -1; }
N() { bash ~/p4/s.sh timeout 8 notify-send "$1" > /dev/null 2>&1 && echo ok || echo FAILS; }
crash() { local p n i; p=$(main); kill -SEGV "$p"; for i in $(seq 1 40); do sleep 0.25; n=$(main); [ -n "$n" ] && [ "$n" != "$p" ] && [ ! -d "/proc/$p" ] && break; n=none; done
  sleep 1; echo "$(date +%T) $1: ended $p, now ${n}, $(systemctl --user show "$U" -p ActiveState -p NRestarts | xargs)"; }
dpkg-query -W notify-osd
systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user restart "$U"; sleep 3; crash "before the first bubble"; echo "   notify-send: $(N first)"
sleep 12; systemctl --user reset-failed "$U"; systemctl --user restart "$U"; sleep 3; echo "   notify-send: $(N hello)"; sleep 3
for k in 1 2 3; do crash "after a bubble, $k"; echo "   notify-send: $(N "after $k")"; sleep 8; done
for k in 1 2 3 4 5 6 7; do crash "in a row, $k"; sleep 2; done; echo "   notify-send: $(N end)"
