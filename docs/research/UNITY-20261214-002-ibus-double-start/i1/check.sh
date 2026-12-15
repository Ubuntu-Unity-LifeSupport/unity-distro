#!/bin/bash
# check.sh TAG FROM - UNITY-20261214-002 I1 check on target2 (as mike over ssh), DC condition 3: with the exec trace
# (trace/execs.bt) running since boot, reads the trace from line FROM (0 = this boot's whole trace) once the current
# compiz is 60 s old, and reports:
#   - every ibus-daemon exec with its parent; "dbus-activated" counts those whose parent is dbus-daemon (must be 0);
#   - the running ibus-daemon processes with their unit and command line (expected: one --daemonize --xim in the
#     session scope);
#   - whether ibus-ui-gtk3 (the panel) and ibus-x11 run, and in which unit;
#   - the logind sessions and their states.
# Prints one summary line "RESULT TAG: dbus-activated=N daemons=N daemonize-in-scope=yes|no panel=yes|no x11=yes|no".
set -u
TAG=$1; FROM=${2:-0}
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
F=$(ls -t /var/log/t002/execs-*.txt | head -1)
echo "== check $TAG $(date -u +%FT%TZ) boot $(uptime -s) trace $(basename $F) from line $FROM; u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon)"
EX=$(tail -n +$((FROM + 1)) "$F" | grep -E "argv: [^ ]*ibus-daemon")
echo "$EX" | sed '/^$/d; s/^/   /'
act=$(echo "$EX" | grep -c "pcomm=dbus-daemon")
unit() { sed -n 's|^0::||p' /proc/$1/cgroup 2>/dev/null; }
n=0; scope=no
for p in $(pgrep -x ibus-daemon); do
  n=$((n + 1)); u=$(unit $p); c=$(tr '\0' ' ' < /proc/$p/cmdline)
  echo "   running $p in $u: $c"
  case "$u $c" in */session-*.scope*--daemonize*) scope=yes;; esac
done
pan=no; x11=no
for p in $(pgrep -u mike -x ibus-ui-gtk3); do pan=yes; echo "   ibus-ui-gtk3 $p in $(unit $p)"; done
for p in $(pgrep -u mike -x ibus-x11); do x11=yes; echo "   ibus-x11 $p in $(unit $p)"; done
loginctl list-sessions --no-legend | while read s rest; do echo "   session $s $(loginctl show-session $s -p Class -p Seat -p State | tr '\n' ' ')"; done
echo "RESULT $TAG: dbus-activated=$act daemons=$n daemonize-in-scope=$scope panel=$pan x11=$x11"
