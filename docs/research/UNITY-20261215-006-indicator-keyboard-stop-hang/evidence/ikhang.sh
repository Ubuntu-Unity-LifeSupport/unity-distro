#!/bin/bash
# ikhang.sh TAG - UNITY-20261215-006 on target (as mike over ssh, sudo): one round of the logs/16 case of
# UNITY-20261214-002. Start `ibus-daemon --replace --panel disable --xim` from this ssh session against the session's
# daemon, log out with Logout(1), and watch indicator-keyboard.service. If it stays in stop-sigterm for more than 3 s,
# read it passively: each thread's state, wchan and kernel stack, a core with gcore, and a backtrace of all threads.
# Output: /var/tmp/a-1215-006/TAG.* ; prints a RESULT line.
set -u
TAG=${1:?tag}; O=/var/tmp/a-1215-006; mkdir -p $O
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
IK=$(systemctl --user show -p MainPID --value indicator-keyboard.service)
echo "== $TAG $(date -u +%FT%TZ) indicator-keyboard $(dpkg-query -W -f '${Version}' indicator-keyboard) pid $IK (up $(ps -o etimes= -p $IK | tr -d ' ') s); ibus-daemon: $(pgrep -a -x ibus-daemon | tr '\n' ' ')"
logger -t a-1215-006 "EVENT $TAG start"
setsid ibus-daemon --replace --panel disable --xim > /dev/null 2>&1 < /dev/null & sleep 5
echo "   ibus-daemon after --replace: $(pgrep -a -x ibus-daemon | tr '\n' ' ')"
sudo systemd-run --quiet --unit=a1215006-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 > /dev/null
t0=$SECONDS; since=""; caught=0
while [ $((SECONDS - t0)) -lt 120 ]; do
  st=$(systemctl --user show -p SubState --value indicator-keyboard.service 2>/dev/null)
  if [ "$st" = stop-sigterm ]; then
    [ -z "$since" ] && since=$SECONDS
    if [ $((SECONDS - since)) -ge 3 ] && [ $caught = 0 ] && kill -0 $IK 2>/dev/null; then
      caught=1
      {
        echo "stop-sigterm since $((since - t0)) s after Logout; pid $IK"
        for t in /proc/$IK/task/*; do
          echo "-- tid ${t##*/} $(cat $t/comm) state $(awk '{print $3}' $t/stat) wchan $(cat $t/wchan) SigPnd $(grep SigPnd $t/status | awk '{print $2}')"
          sudo cat $t/stack 2>/dev/null | head -12
        done
        grep -E 'SigBlk|SigIgn|SigCgt|ShdPnd' /proc/$IK/status
      } > $O/$TAG.threads.txt 2>&1
      sudo timeout 30 gcore -o $O/$TAG.core $IK > $O/$TAG.gcore.log 2>&1
      sudo timeout 30 gdb -q -batch -iex "set debuginfod enabled off" -p $IK -ex "info threads" -ex "thread apply all bt" > $O/$TAG.bt.txt 2>&1
    fi
  elif [ -n "$since" ] && [ "$st" != stop-sigterm ]; then
    break
  fi
  sleep 1
done
echo "RESULT $TAG: indicator-keyboard in stop-sigterm $( [ -n "$since" ] && echo "$((SECONDS - since)) s" || echo "not seen"); captured: $caught"
journalctl --user -b --no-pager -o short-precise --since "-150s" -u indicator-keyboard.service | tail -6
