#!/bin/bash
# net.sh - target, as mike: notify-osd ended by SIGSEGV after it has shown a bubble (the helper of gtk-nocsd runs then), with the unit as it is, with
# Restart=on-failure, and with ExitType=main as well. The crash reports of notify-osd from this run are this script's.
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
U='app-notify\x2dosd\x2dunity@autostart.service'; G=/sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/app.slice/$U; O=/run/user/1000/systemd/user/$U.d
st() { echo "$(date +%T) $1: $(for p in $(cat "$G/cgroup.procs" 2>/dev/null); do echo "$p/$(cat /proc/$p/comm)"; done | xargs) | $(systemctl --user show "$U" -p ActiveState -p Result -p NRestarts | xargs)"; }
N() { bash ~/p4/s.sh timeout 8 notify-send "$1" > /dev/null 2>&1 && echo "   notify-send: ok" || echo "   notify-send: FAILS"; }
for mode in as-is on-failure exittype-main; do
  rm -rf "${O:?}"; mkdir -p "$O"
  [ $mode = as-is ] || printf '[Service]\nRestart=on-failure\nRestartSec=1s\nRestartPreventExitStatus=1\n' > "$O/60-test.conf"
  [ $mode = exittype-main ] && echo 'ExitType=main' >> "$O/60-test.conf"
  systemctl --user daemon-reload; systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user restart "$U"; sleep 2; N hello; sleep 3
  echo "== $mode"; st start
  for n in 1 2; do p=$(cat "$G/cgroup.procs" | while read -r q; do [ "$(cat /proc/$q/comm)" = notify-osd ] && echo "$q"; done | head -1); [ -n "$p" ] && kill -SEGV "$p"; sleep 5; st "after crash $n (of $p)"; N "after $n"; sleep 3; done
done
rm -rf "${O:?}"; systemctl --user daemon-reload; systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user restart "$U"; sleep 1; st end
