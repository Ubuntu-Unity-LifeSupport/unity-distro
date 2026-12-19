#!/bin/bash
# UNITY-20261219-001: the shutdown order by ordinary administration, no crafted input: with accounts-daemon stopped
# (runtime mask, as activation is refused during shutdown), end mike's seat0 session with loginctl terminate-session
# while the user manager stays up, so indicator-session-service sees logind's SessionRemoved as it does at poweroff.
TAG=$1
P=$(ps -C indicator-sessi -o pid= | tr -d ' ')
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" {print $1}')
echo "indicator pid $P version $(dpkg-query -W -f '${Version}' indicator-session) deleted maps: $(grep -c '(deleted)' /proc/$P/maps); seat0 session $S"
logger -t a-1219 "EVENT $TAG logout start"
sudo systemctl mask --runtime accounts-daemon.service
sudo systemctl stop accounts-daemon.service
sleep 3
echo "before terminate: indicator pid $(ps -C indicator-sessi -o pid= | tr -d ' '), accounts-daemon $(systemctl is-active accounts-daemon.service)"
sudo loginctl terminate-session "$S"
sleep 10
echo "10 s after terminate: indicator pid now '$(ps -C indicator-sessi -o pid= | tr -d ' ')' (was $P)"
sudo systemctl unmask --runtime accounts-daemon.service
journalctl -b --no-pager -o short-precise --since "-40s" | grep -E "indicator-session|users.c|Removed session|dumped core|apport" | head -8 | cut -c1-220
echo "crash files: $(ls -1 /var/crash | grep -c indicator-session) indicator-session"
