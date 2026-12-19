#!/bin/bash
# nt2.sh SET - UNITY-20261214-004 on target2 (as mike over ssh): the cases the first Verifier pass found missing, in the
# running Unity session with the installed notify-osd, plus dbus-monitor on org.gnome.ScreenSaver for the whole run.
# SET: ll (light-locker must be running, it locks) or unity (light-locker stopped, Unity locks).
# Cases:
#   queued-behind   three ordinary bubbles unlocked (one shown, two queued), lock at once; the queued ones must be held
#   queued-visible  the same with the first bubble already on screen before the other two arrive and the lock follows
#   fs-at-unlock   a fullscreen window up before the lock, two held; at unlock all ids reason 1, no summary
#   spoof-signal    held entry, then ActiveChanged(false) emitted by another connection (not the owner); nothing may
#                   be released until the real unlock
#   relock-shots    re-lock with the summary queued behind a critical bubble; screenshots every 4 s after the second
#                   unlock so the combined summary is caught on screen
# CASES="a b" runs only those cases. Screenshots in /var/tmp/.t004/nt2-SET-*.png; the ScreenSaver signals in /var/tmp/.t004/nt2-SET-ss.txt.
set -u
SET=${1:?ll|unity}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
mkdir -p /var/tmp/.t004
N=/home/mike/p1/nclient
L="x:loginctl lock-session $S"
U="x:loginctl unlock-session $S"
V="x:sh -c 'sudo chvt 7; xdotool mousemove_relative -- 1 1'"  # the mouse move resets X idle: light-locker re-locks at once after 300 s without input
shot() { echo "x:gnome-screenshot -f /var/tmp/.t004/nt2-$SET-$1.png"; }
if [ "$SET" = unity ]; then p=$(pgrep -u mike -x light-locker) && { kill -TERM $p; sleep 3; }; fi
# light-locker refuses to start once Unity has taken org.gnome.ScreenSaver, so the ll set needs a fresh session
if [ "$SET" = ll ]; then pgrep -u mike -x light-locker >/dev/null || { echo "light-locker not running: cold boot first"; exit 1; }; fi
pgrep -u mike -x notify-osd >/dev/null || { setsid /usr/libexec/notify-osd > /tmp/nosd.log 2>&1 < /dev/null & sleep 2; }
nosd=$(pgrep -u mike -x notify-osd | head -1)
owner=$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.gnome.ScreenSaver 2>/dev/null | grep -o ':[0-9.]*')
ownerpid=$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID org.gnome.ScreenSaver 2>/dev/null | grep -o '[0-9]\+' | tail -1)
echo "== nt2 $SET $(date -u +%FT%TZ) boot $(uptime -s); notify-osd $(dpkg-query -W -f='${Version}' notify-osd) pid $nosd; session $S; light-locker $(pgrep -u mike -x light-locker || echo none); screensaver owner $owner pid $ownerpid ($(cat /proc/$ownerpid/comm 2>/dev/null))"
dbus-monitor --session "type='signal',interface='org.gnome.ScreenSaver'" > /var/tmp/.t004/nt2-$SET-ss.txt 2>&1 & M=$!; sleep 0.5
run() { local name=$1; shift; [ -n "${CASES:-}" ] && [[ " $CASES " != *" $name "* ]] && return; [ "$(loginctl show-session $S -p LockedHint --value)" = yes ] && echo "   WARNING: session already locked at start of $name"; echo "-- case $name $(date -u +%T.%N | cut -c1-12)"; $N "$@" | sed 's/^/   /'; echo "   LockedHint $(loginctl show-session $S -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"; sleep 2; }

run queued-behind n:A:q1 n:B:q2 n:C:q3 s:0.3 "$L" s:12 "$U" "$V" s:1 "$(shot queued-behind)" s:12
run queued-visible n:A:v1 s:1.5 "$(shot queued-visible-before)" n:B:v2 n:C:v3 s:0.3 "$L" s:6 "$U" "$V" s:1 "$(shot queued-visible)" s:6 "$(shot queued-visible-2)" s:12  # 6 s lock: light-locker blanks after ~10 s locked and then re-locks right after an unlock
run fs-at-unlock "x:sh -c 'xterm -fullscreen -e sleep 40 >/dev/null 2>&1 &'" s:3 "$L" s:4 n:A:fa n:B:fb s:1 "$U" "$V" s:2 "$(shot fs-at-unlock)" "x:pkill -u mike -x xterm" s:2
run spoof-signal "$L" s:4 n:A:sp s:1 "x:gdbus emit --session -o /org/gnome/ScreenSaver -s org.gnome.ScreenSaver.ActiveChanged false" s:3 "$(shot spoof-locked)" "$U" "$V" s:1.5 "$(shot spoof-after-unlock)" s:12
run relock-shots "$L" s:4 n:Sys:crit2:critical n:A:a1 n:B:b1 s:1 "$U" "$V" s:0.5 "$L" s:4 n:C:c1 s:1 "$U" "$V" s:1 "$(shot relock-01)" s:4 "$(shot relock-05)" s:4 "$(shot relock-09)" s:4 "$(shot relock-13)" s:4 "$(shot relock-17)" s:4 "$(shot relock-21)" s:8
kill $M
echo "-- ScreenSaver signals (sender, member, value):"
awk '/^signal/{for(i=1;i<=NF;i++){if($i~/^sender=/)s=$i; if($i~/^member=/)m=$i; if($i~/^time=/)t=$i}; getline; print "   " t, s, m, $0}' /var/tmp/.t004/nt2-$SET-ss.txt
