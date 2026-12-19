#!/bin/bash
# ikexit.sh logout TAG | poweroff-check TAG - UNITY-20261215-006 on target (as mike over ssh).
#   logout TAG         writes a journal marker and logs out with SessionManager.Logout(1)
#   check TAG [BOOT]   indicator-keyboard.service's stops in the user journal since the marker (BOOT 0) or in the
#                      previous boot (BOOT -1), with durations and any timeout (C locale)
set -u
export LC_ALL=C
case ${1:?} in
logout)
  logger -t a-1215-006 "EVENT ${2:?tag} logout"
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus timeout 10 gdbus call --session --dest org.gnome.SessionManager \
    --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 > /dev/null; echo "logout requested" ;;
check)
  B=${3:-0}
  if [ "$B" = 0 ]; then S=$(journalctl -b -t a-1215-006 -o short-iso | grep "EVENT $2 logout" | tail -1 | awk '{print $1}'); A="--since $S"; else A=""; fi
  echo "== $2 boot $B indicator-keyboard $(dpkg-query -W -f '${Version}' indicator-keyboard)"
  journalctl --user -b "$B" --no-pager -o short-unix $A -u indicator-keyboard.service \
   | awk '/Stopping indicator-keyboard/{a=$1} /timed out|Killing/{to++} /Stopped indicator-keyboard/{ if (a) { d=$1-a; n++; if (d>max) max=d; a=0 } }
          END { printf "   indicator-keyboard stops %d, max %.3f s, timeouts %d\n", n, max, to }' ;;
esac
