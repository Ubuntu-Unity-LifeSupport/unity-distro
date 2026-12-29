#!/bin/bash
# limit.sh - target, as mike: notify-osd ended by SIGKILL as soon as it is there, until systemd gives up; what then
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
U='app-notify\x2dosd\x2dunity@autostart.service'
systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user restart "$U"; sleep 1; n=0; t0=$(date +%s)
while [ $n -lt 12 ]; do p=$(ps -C notify-osd -o pid= | xargs); if [ -n "$p" ]; then kill -KILL $p; n=$((n + 1)); fi; sleep 0.2; [ "$(systemctl --user show "$U" -p ActiveState --value)" = failed ] && break; done
sleep 3; echo "ended $n times in $(($(date +%s) - t0)) s: $(systemctl --user show "$U" -p ActiveState -p Result -p NRestarts | xargs)"
bash ~/p4/s.sh timeout 8 notify-send x > /dev/null 2>&1 && echo "notify-send: ok" || echo "notify-send: FAILS"
systemctl --user reset-failed "$U"; systemctl --user start "$U"; sleep 1; echo "started by hand: pid $(ps -C notify-osd -o pid= | xargs)"
