#!/bin/bash
# t5.sh CASE - UNITY-20261220-002 test 5 on target2 (as mike over ssh): a hand-placed lock stamp, then a Unity start
# that reads it (compiz killed with SIGKILL so that no destructor removes the stamp; unity7.service restarts it).
#   CASE: empty | garbage | live (the id of a live ssh session of the user) | mode000
# Expect a prompt in every case; the log line names the row. Afterwards the session is unlocked with
# `loginctl unlock-session` and the stamp removed.
set -u
CASE=${1:?case}
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
F=/run/user/1000/unity/locked.stamp
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
locked() { timeout 3 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>&1 | tr -d '\n'; }
t0=$(date '+%F %T')
rm -f $F
case $CASE in
  empty) : > $F ;;
  garbage) printf '../3 x' > $F ;;
  live) L=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4!="seat0" && $6=="user" && $1!="'$S'"{print $1}' | head -1); printf '%s' "$L" > $F; echo "  live other session $L: $(loginctl show-session $L -p State -p Service --value | tr '\n' ' ')" ;;
  mode000) printf '%s' "$S" > $F; chmod 000 $F ;;
esac
echo "== t5 $CASE $(date -u +%T)Z session $S, stamp $(stat -c '%a %s' $F) content '$(cat $F 2>&1)'"
old=$(pgrep -u mike -x compiz); kill -KILL $old
for i in $(seq 1 60); do
  new=$(pgrep -u mike -x compiz)
  [ -n "$new" ] && [ "$new" != "$old" ] && [ -n "$(locked | grep -E 'true|false')" ] && break
  sleep 1
done
sleep 5
echo "  after: new compiz ${new:-none}, IsLocked $(locked) LockedHint $(loginctl show-session $S -p LockedHint --value)"
journalctl --user --no-pager -o short-precise --since "$t0" | grep -E "Lock stamp" | cut -c1-260 | sed 's/^/  log: /'
sudo loginctl unlock-session $S; sleep 4; chmod 600 $F 2>/dev/null; rm -f $F
echo "  unlocked: IsLocked $(locked) LockedHint $(loginctl show-session $S -p LockedHint --value), stamp removed"
