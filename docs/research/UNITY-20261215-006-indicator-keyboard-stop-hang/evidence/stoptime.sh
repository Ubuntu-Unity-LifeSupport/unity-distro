#!/bin/bash
# stoptime.sh TAG LOAD N - UNITY-20261215-006 on target (as mike over ssh): N restarts of indicator-keyboard.service
# (systemd's SIGTERM to the running instance), 3 s after each start, with LOAD none | switch (input source switched
# every 0.1 s) | flood (switched without pause). Reports each stop's duration from the user journal (C locale).
set -u
TAG=${1:?tag}; LOAD=${2:?load}; N=${3:?N}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
export LC_ALL=C
K=org.gnome.desktop.input-sources; cur0=$(gsettings get $K current)
case $LOAD in
  switch) ( while :; do gsettings set $K current 0; sleep 0.1; gsettings set $K current 1; sleep 0.1; done ) & BUSY=$! ;;
  flood)  ( while :; do gsettings set $K current 0; gsettings set $K current 1; done ) & BUSY=$! ;;
  *) BUSY= ;;
esac
t0=$(date '+%F %T'); sleep 1
for i in $(seq 1 $N); do sleep 3; timeout 120 systemctl --user restart indicator-keyboard.service; done
[ -n "$BUSY" ] && { kill $BUSY; wait $BUSY 2>/dev/null; }
gsettings set $K current "${cur0#uint32 }"
P=$(systemctl --user show -p MainPID --value indicator-keyboard.service)
echo "== $TAG load $LOAD, $N restarts since $t0; indicator-keyboard $(dpkg-query -W -f '${Version}' indicator-keyboard); now pid $P SigCgt $(grep SigCgt /proc/$P/status | awk '{print $2}')"
journalctl --user -b --no-pager -o short-unix --since "$t0" -u indicator-keyboard.service \
 | awk '/Stopping indicator-keyboard/{a=$1} /timed out|Killing/{to++} /Stopped indicator-keyboard/{ if (a) { d=$1-a; n++; s+=d; if (d>max) max=d; if (d>1) slow++; a=0 } }
        END { printf "   stops %d, mean %.3f s, max %.3f s, >1 s %d, timeouts %d\n", n, (n?s/n:0), max, slow, to }'
