#!/bin/bash
# observe.sh TAG CELL N [WAIT] - UNITY-20261216-001 on target2 (as mike over ssh): runs cell.sh under passive observers
# and writes ~/p1/TAG-*.txt:
#   TAG-cell.txt     cell.sh output;
#   TAG-dbus.txt     dbus-monitor (session bus) for interface com.canonical.Unity.Panel.Service: ShowEntry calls, the
#                    EntryActivated signals with geometry, and the other panel service traffic, with timestamps;
#   TAG-journal.txt  the user journal of unity-panel-service-lockscreen, unity-panel-service, indicator-session and
#                    compiz lines, and lightdm.log lines, since the start.
# No probes, no keymap options: the counted baseline.
set -u
TAG=${1:?tag}; shift
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
O=/home/mike/p1; T0=$(date '+%F %T')
L0=$(sudo cat /var/log/lightdm/lightdm.log | wc -l)
dbus-monitor --session --monitor "interface='com.canonical.Unity.Panel.Service'" 2>&1 \
  | while IFS= read -r l; do printf '%s %s\n' "$(date -u +%T.%N | cut -c1-12)" "$l"; done > $O/$TAG-dbus.txt &
M=$!; sleep 1
bash $O/cell.sh "$@" > $O/$TAG-cell.txt 2>&1
sleep 1; kill $M 2>/dev/null; pkill -u mike -x dbus-monitor
{ echo "== user journal since $T0"
  journalctl --user --since "$T0" --no-pager -o short-precise | grep -E 'unity-panel|indicator-session|compiz|unity-lock'
  echo "== lightdm.log from line $L0"; sudo tail -n +$L0 /var/log/lightdm/lightdm.log | grep -vE 'Got [0-9]+ message|Prompt greeter|pam_'; } > $O/$TAG-journal.txt 2>&1
tail -1 $O/$TAG-cell.txt
