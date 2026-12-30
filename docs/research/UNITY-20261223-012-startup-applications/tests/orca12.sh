#!/bin/bash
# orca12.sh on|off|pages - target: Orca with its log of speech on the page; pages: every page of System Settings opened once
export XDG_RUNTIME_DIR=/run/user/1000
stop() { for q in $(ps -C unity-control-center -o pid=); do kill "$q"; done; sleep 1; }
case $1 in
on) rm -f /tmp/orca.out; (nohup bash ~/p4/s.sh orca --replace --debug-file=/tmp/orca.out > /dev/null 2>&1 < /dev/null &); sleep 12; bash ~/p4/page.sh; bash ~/p4/crit.sh click 600 401; sleep 2 ;;
off) grep -h "SPEECH OUTPUT" /tmp/orca.out | sed "s/ {'established.*//; s/.*SPEECH OUTPUT: //" | cut -c1-220; for q in $(ps -C orca -o pid=); do kill "$q"; done; sleep 2; rm -f /tmp/orca.out; ls ~/.config/autostart | wc -l ;;
pages) stop; for p in $(grep -lh "X-Unity-Settings-Panel=" /usr/share/applications/*.desktop | xargs grep -h "^X-Unity-Settings-Panel=" | cut -d= -f2 | sort -u); do
    systemd-run --user --collect --quiet --unit="pg-$p" unity-control-center "$p"; sleep 4
    echo "$p: $(ps -C unity-control-center -o pid= | wc -l) running, title $(bash ~/p4/s.sh xprop -root _NET_ACTIVE_WINDOW | grep -o '0x[0-9a-f]*' | head -1 | xargs -I{} bash ~/p4/s.sh xprop -id {} _NET_WM_NAME | cut -d= -f2)"; stop
  done; ls -t --time-style=+%T -l /var/crash | head -3 ;;
esac
