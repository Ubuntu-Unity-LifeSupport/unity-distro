#!/bin/bash
# rows.sh - target, as mike: rows of UNITY-20261229-010 on the installed notify-osd. It ends notify-osd by SIGSEGV six times: the crash reports of
# notify-osd from this run are made by this script.
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
U='app-notify\x2dosd\x2dunity@autostart.service'
R() { bash ~/p4/s.sh "$@"; }
p() { echo "$(date +%T) $1: pid $(ps -C notify-osd -o pid= | xargs), $(systemctl --user show "$U" -p ActiveState -p NRestarts -p Result | xargs)"; }
fresh() { systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user restart "$U"; sleep 2; }
dpkg-query -W notify-osd; systemctl --user show "$U" -p Restart -p RestartUSec -p RestartPreventExitStatus -p DropInPaths
echo "== crash: comes back"; fresh; p before; kill -SEGV "$(ps -C notify-osd -o pid= | tr -d ' ')"; sleep 4; p after; R notify-send "after a crash" && echo "notify-send: ok"
echo "== five more crashes, one after the other"; fresh; for i in 1 2 3 4 5; do q=$(ps -C notify-osd -o pid= | tr -d ' '); [ -n "$q" ] && kill -SEGV "$q"; sleep 1.6; done; sleep 3; p after; R notify-send "after five" && echo "notify-send: ok"
echo "== another program has the name before the start"; systemctl --user stop "$U"; sleep 1; R python3 ~/p4/nameowner.py 14 & sleep 2; systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user start "$U"; sleep 8; p "while it has it"; wait
echo "== another program takes the name over"; fresh; p before; R python3 ~/p4/nameowner.py 10 replace & sleep 7; p "while it has it"; wait
echo "== 510 notifications"; fresh; p before
for r in 1 2; do R python3 ~/p4/full.py 75 > /dev/null 2>&1 & sleep 5; R timeout 100 python3 ~/p4/plain.py 255; wait; sleep 14; p "after part $r"; done
R notify-send "after 510" && echo "notify-send: ok"; sleep 1; p end
