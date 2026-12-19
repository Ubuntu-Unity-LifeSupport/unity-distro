#!/bin/bash
# UNITY-20261215-009 unity-panel-service-lockscreen.service with Unity as the locker (light-locker ended, as a user who
# disabled it). Passive: no change to the units. usage: llp.sh NAME STEP   (as mike over ssh; /tmp/c015/m/NAME)
#  prep    : end light-locker, state
#  lock    : loginctl lock-session, 5 s, state
#  unlock  : loginctl unlock-session, 5 s, state
#  segv    : SEGV compiz, wait for a new compiz + 10 s, state
#  killp   : SEGV the lockscreen panel service, 5 s, state
#  xloss   : sudo systemctl restart lightdm (X server gone under the session); then the caller waits for the next session
#  after   : state + the unit's journal of this boot
#  logout  : loginctl terminate-session of the seat0 session (caller waits)
N=$1; STEP=$2; D=/tmp/c015/m/$N; mkdir -p $D
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
cd /tmp/c015 || exit 1
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user" && $3=="mike"{print $1}' | tail -1)
U=unity-panel-service-lockscreen.service
own() { gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID "$1" 2>/dev/null | grep -o '[0-9]*' | tail -1; }
st() { echo "$(date +%T.%3N) $1: session $S vt $(cat /sys/class/tty/tty0/active) hint $(loginctl show-session $S -p LockedHint --value) unity $(timeout 5 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>&1 | cut -c1-20) compiz $(pgrep -x compiz) target $(systemctl --user is-active unity-screen-locked.target) panel-ls $(systemctl --user show -p ActiveState -p SubState -p MainPID -p NRestarts -p ExecMainStatus --value $U | tr '\n' ' ') ls-name $(own com.canonical.Unity.Panel.Service.LockScreen) guard $(systemctl --user is-active unity-lock-guard@$S.service)"; }
{
  echo "case $N step $STEP boot $(cat /proc/sys/kernel/random/boot_id) unity $(dpkg-query -W -f '${Version}' unity) unity-session $(dpkg-query -W -f '${Version}' unity-session) $(date -u +%FT%TZ)"
  case $STEP in
    prep) p=$(pgrep -u mike -x light-locker) && { kill -TERM $p; sleep 3; }; echo "light-locker $(pgrep -x light-locker || echo none) gss-owner $(own org.gnome.ScreenSaver) compiz $(pgrep -x compiz)"; st prep ;;
    lock) st before; loginctl lock-session $S; echo "$(date +%T.%3N) LOCK"; sleep 5; st locked ;;
    unlock) loginctl unlock-session $S; echo "$(date +%T.%3N) UNLOCK"; sleep 5; st unlocked ;;
    segv) C0=$(pgrep -x compiz); kill -SEGV $C0; echo "$(date +%T.%3N) SEGV compiz $C0"
      T=$((SECONDS+60)); until { C1=$(pgrep -x compiz); [ -n "$C1" ] && [ "$C1" != "$C0" ]; } || [ $SECONDS -ge $T ]; do sleep 0.5; done
      sleep 10; st "after segv" ;;
    killp) P=$(systemctl --user show -p MainPID --value $U); kill -SEGV $P; echo "$(date +%T.%3N) SEGV panel-ls $P"; sleep 5; st "after panel segv" ;;
    xloss) st before; echo "$(date +%T.%3N) restart lightdm"; sudo systemctl restart lightdm ;;
    logout) st before; echo "$(date +%T.%3N) terminate-session $S"; sudo loginctl terminate-session $S ;;
    after) st after; journalctl --user -b --no-pager -o short-precise -u $U -u unity-screen-locked.target | tail -40 ;;
  esac
} >> $D/record.txt 2>&1
tail -n 14 $D/record.txt
