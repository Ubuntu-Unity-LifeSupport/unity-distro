#!/bin/bash
# nt.sh SET - UNITY-20261214-004 on target2 (as mike over ssh): notification cases in the running Unity session with
# the installed notify-osd. Each case runs ~/p1/nclient (one D-Bus connection: Notify replies and NotificationClosed
# with times) with loginctl lock/unlock and screenshots (/var/tmp/.t004/SET-CASE-*.png) as steps.
# SET: ll (light-locker locks), unity (light-locker stopped, Unity locks), en (notify-osd restarted with LANG=C.UTF-8,
# light-locker locks; only the summary case).
# CASES="a b" runs only those cases.
set -u
SET=${1:?ll|unity|en}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
mkdir -p /var/tmp/.t004
N=/home/mike/p1/nclient
L="x:loginctl lock-session $S"
U="x:loginctl unlock-session $S"
V="x:sudo chvt 7"
shot() { echo "x:gnome-screenshot -f /var/tmp/.t004/$SET-$1.png"; }
if [ "$SET" = unity ]; then p=$(pgrep -u mike -x light-locker) && { kill -TERM $p; sleep 3; }; fi
if [ "$SET" = en ]; then
  pkill -u mike -x notify-osd; sleep 1
  LANG=C.UTF-8 LANGUAGE= setsid /usr/libexec/notify-osd > /tmp/nosd-en.log 2>&1 < /dev/null & sleep 2
fi
nosd=$(pgrep -u mike -x notify-osd | head -1)
echo "== nt $SET $(date -u +%FT%TZ) boot $(uptime -s); notify-osd $(dpkg-query -W -f='${Version}' notify-osd) pid ${nosd:-none} LANG=$(tr '\0' '\n' < /proc/${nosd:-1}/environ 2>/dev/null | grep -E '^LANG=' | head -1); session $S; light-locker $(pgrep -u mike -x light-locker || echo none); screensaver owner $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID org.gnome.ScreenSaver 2>/dev/null | grep -o '[0-9]\+' | tail -1)"
run() { local name=$1; shift; [ -n "${CASES:-}" ] && [[ " $CASES " != *" $name "* ]] && return; echo "-- case $name"; $N "$@" | sed 's/^/   /'; echo "   LockedHint $(loginctl show-session $S -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"; sleep 2; }

run summary "$L" s:4 n:Mail:m1 n:Chat:c1 n:Chat:c2 s:1 "$(shot summary-locked)" "$U" "$V" s:1.5 "$(shot summary)" s:12
[ "$SET" = en ] && { pkill -u mike -x notify-osd; exit 0; }
run single "$L" s:4 n:Mail:only s:1 "$U" "$V" s:1.5 "$(shot single)" s:12
run unlocked n:Mail:plain s:1.5 "$(shot unlocked)" s:11
run critical "$L" s:4 n:Sys:crit:critical s:2 "$U" "$V" s:1 "$(shot critical)" s:2
run sync-osd n:Vol:vol:sync s:1 "$(shot sync-unlocked)" "$L" s:4 n:Vol:vol2:sync s:1 "$U" "$V" s:2 "$(shot sync-after-unlock)" s:3
run replace "$L" s:4 n:Player:Song1 n:Player:Song2:replace=last s:1 "$U" "$V" s:1.5 "$(shot replace)" s:12
run close-held "$L" s:4 n:A:x s:0.5 c:last s:0.5 "$U" "$V" s:3
run relock-queued "$L" s:4 n:Sys:crit2:critical n:A:a1 n:B:b1 s:1 "$U" "$V" s:0.5 "$L" s:4 n:C:c1 s:1 "$U" "$V" s:1 "$(shot relock-1)" s:12 "$(shot relock-2)" s:12
run fullscreen "x:sh -c 'xterm -fullscreen -e sleep 30 >/dev/null 2>&1 &'" s:3 n:Mail:fs s:2 "$(shot fullscreen)" "x:pkill -u mike -x xterm" s:1
