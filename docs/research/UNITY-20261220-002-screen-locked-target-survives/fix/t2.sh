#!/bin/bash
# t2.sh HOW - UNITY-20261220-002 test 2 on target2 (as mike over ssh): Unity's own lock in the running session, then a
# Unity restart in the same session, and whether Unity comes back locked and by which row.
#   HOW: segv    - kill -SEGV compiz
#        kill    - kill -KILL compiz
#        restart - systemctl --user restart unity7.service
# light-locker is ended first (test-only) so that Unity's own lockscreen locks. Afterwards the session is unlocked with
# `loginctl unlock-session` (root; Unity unlocks on logind's Unlock), so the next case starts unlocked.
set -u
HOW=${1:?how}
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
locked() { timeout 3 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>&1 | tr -d '\n'; }
t0=$(date '+%F %T')
echo "== t2 $HOW $(date -u +%T)Z session $S, compiz $(pgrep -u mike -x compiz)"
pkill -u mike -x light-locker && sleep 4
loginctl lock-session $S
for i in $(seq 1 20); do [ "$(locked)" = "(true,)" ] && break; sleep 1; done
sleep 3
echo "  before: IsLocked $(locked) LockedHint $(loginctl show-session $S -p LockedHint --value) stamp '$(cat /run/user/1000/unity/locked.stamp 2>&1)'"
old=$(pgrep -u mike -x compiz)
case $HOW in
  segv) kill -SEGV $old ;;
  kill) kill -KILL $old ;;
  restart) systemctl --user restart unity7.service ;;
esac
echo "  $HOW at $(date -u +%T)Z (old compiz $old)"
for i in $(seq 1 60); do
  new=$(pgrep -u mike -x compiz)
  [ -n "$new" ] && [ "$new" != "$old" ] && [ -n "$(locked | grep -E 'true|false')" ] && break
  sleep 1
done
sleep 5
echo "  after: new compiz ${new:-none}, IsLocked $(locked) LockedHint $(loginctl show-session $S -p LockedHint --value) VT $(cat /sys/class/tty/tty0/active) stamp '$(cat /run/user/1000/unity/locked.stamp 2>&1)' unity7 $(systemctl --user show unity7.service -p ActiveState -p NRestarts | tr '\n' ' ')"
journalctl --user --no-pager -o short-precise --since "$t0" | grep -E "Lock stamp" | cut -c1-260 | sed 's/^/  log: /'
sudo loginctl unlock-session $S; sleep 4
echo "  unlocked: IsLocked $(locked) LockedHint $(loginctl show-session $S -p LockedHint --value) stamp '$(cat /run/user/1000/unity/locked.stamp 2>&1)'"
