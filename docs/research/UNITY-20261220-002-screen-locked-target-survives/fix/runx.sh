#!/bin/bash
# runx.sh TAG LOCKER END [STOPTARGET] - UNITY-20261220-002 on target2 (as mike over ssh; the caller keeps another ssh
# session open so the user manager survives). Prepares a session end; the next login is made at the greeter with
# real keys afterwards, and lockstate.sh reads the result.
#   LOCKER: unity - end light-locker (SIGTERM, test-only) so Unity owns org.gnome.ScreenSaver, then lock-session;
#           ll    - lock-session with light-locker in place.
#   END:    locked   - loginctl terminate-session while locked;
#           unlocked - unlock first (loginctl unlock-session, an authenticated-equivalent root call), then terminate.
#   STOPTARGET: yes - after the session is gone, `systemctl --user stop unity-screen-locked.target` before the login.
# Bus recordings (system: login1 + DisplayManager; user session bus) in /tmp/x-TAG-sys.txt and /tmp/x-TAG-user.txt.
set -u
TAG=$1; LOCKER=$2; END=$3; STOP=${4:-no}
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
sudo nohup timeout 600 busctl monitor --system org.freedesktop.DisplayManager org.freedesktop.login1 > /tmp/x-$TAG-sys.txt 2>&1 &
nohup timeout 600 busctl --user monitor > /tmp/x-$TAG-user.txt 2>&1 &
sleep 2
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
# Unity must be up first (it owns com.canonical.Unity); light-locker starts much earlier since unity-session +unity11.
for i in $(seq 1 120); do
  [ "$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.NameHasOwner com.canonical.Unity 2>/dev/null)" = "(true,)" ] && break; sleep 1
done
sleep 10
echo "== runx $TAG locker=$LOCKER end=$END stoptarget=$STOP $(date -u +%T)Z: seat0 session $S (queried)"
if [ "$LOCKER" = unity ]; then
  echo "  ending light-locker $(pgrep -u mike -x light-locker | tr '\n' ' ')"; pkill -u mike -x light-locker; sleep 4
fi
loginctl lock-session $S
for i in $(seq 1 30); do [ "$(loginctl show-session $S -p LockedHint --value)" = yes ] && break; sleep 1; done; sleep 4
bash ~/p1/lockstate.sh "$TAG-locked" | grep -E "session |ScreenSaver|IsLocked|screen-locked|guard"
if [ "$END" = unlocked ]; then
  sudo loginctl unlock-session $S; sleep 6
  bash ~/p1/lockstate.sh "$TAG-unlocked" | grep -E "session |IsLocked|screen-locked|guard"
fi
sudo loginctl terminate-session $S
for i in $(seq 1 30); do loginctl list-sessions --no-legend | grep -q " $S " || break; sleep 1; done; sleep 4
bash ~/p1/lockstate.sh "$TAG-ended" | grep -E "screen-locked|unity7|lockscreen|guard"
if [ "$STOP" = yes ]; then systemctl --user stop unity-screen-locked.target; echo "  stopped the target: $(systemctl --user is-active unity-screen-locked.target)"; fi
echo "  ready for the login at $(date -u +%T)Z"
