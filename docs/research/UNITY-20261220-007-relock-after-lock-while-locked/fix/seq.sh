#!/bin/bash
# seq.sh TAG - UNITY-20261220-007 on target2 (as mike over ssh): A's sequence from UNITY-20261220-004's runs, with the
# session bus and the system bus (login1 + DisplayManager) recorded to /tmp/q-TAG-user.txt and /tmp/q-TAG-sys.txt:
#   lock; cinnamon-session-quit --logout while locked; Unity RequestLogout while locked; lock again.
# The password is typed at the greeter with real keys afterwards; then check.sh TAG reads the result.
set -u
TAG=${1:?tag}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user" {print $1}')
sudo nohup timeout 900 busctl monitor --system org.freedesktop.DisplayManager org.freedesktop.login1 > /tmp/q-$TAG-sys.txt 2>&1 &
nohup timeout 900 busctl --user monitor > /tmp/q-$TAG-user.txt 2>&1 &
sleep 2
echo "== $TAG $(date -u +%FT%T)Z session $S (queried), unity-session $(dpkg-query -W -f='${Version}' unity-session), light-locker $(pgrep -u mike -x light-locker)"
loginctl lock-session "$S"; sleep 13
echo "locked $(date -u +%T)Z: LockedHint $(loginctl show-session $S -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"
( timeout 60 cinnamon-session-quit --logout >/dev/null 2>&1 & ); sleep 3
echo "logout request sent $(date -u +%T)Z"
timeout 10 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.RequestLogout >/dev/null 2>&1
echo "Unity RequestLogout sent $(date -u +%T)Z"
sleep 3; loginctl lock-session "$S"; sleep 2
echo "relocked $(date -u +%T)Z: LockedHint $(loginctl show-session $S -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"
