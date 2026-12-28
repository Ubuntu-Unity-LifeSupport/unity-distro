#!/bin/bash
# rows.sh NAME N LIBDIR MODE: rows 1 to 4 of UNITY-20261228-002, in the test root. MODE gone = manager ends first; order = compiz ends first; vg = gone under valgrind; stay = manager gone, compiz runs on for a minute
D=/w/r-$1; mkdir $D && mkdir $D/run && cd $D || exit 1
export HOME=$D/run XDG_RUNTIME_DIR=$D/run LC_ALL=C.UTF-8; chmod 700 run; mkdir -p /tmp/.ICE-unix; chmod 1777 /tmp/.ICE-unix
Xvfb :$2 -screen 0 800x600x24 -nolisten tcp > xvfb.log 2>&1 & X=$!; export DISPLAY=:$2; sleep 2
/w/sm $D/addr 200 > sm.log 2>&1 & M=$!; sleep 1; export SESSION_MANAGER=$(cat addr)
[ "$3" = - ] || export LD_LIBRARY_PATH=$3
V=; [ "$4" = vg ] && V="valgrind --log-file=$D/vg.log --num-callers=14"
$V /usr/bin/compiz --replace core > compiz.log 2>&1 & C=$!
for i in $(seq 1 80); do grep -q registered sm.log && break; sleep 0.5; done; sleep 3
grep -q registered sm.log || echo "$1: NOT REGISTERED, row void"
[ $4 = order ] || kill -USR1 $M; sleep 2
if [ $4 = stay ]; then
  xmessage -name w1 hello > /dev/null 2>&1 & W=$!; sleep 3
  a=$(awk '{print $14+$15}' /proc/$C/stat); sleep 60; b=$(awk '{print $14+$15}' /proc/$C/stat)
  id=$(xwininfo -name w1 2>/dev/null | awk '/Window id/ {print $4}'); [ -n "$id" ] || id=$(xdotool search --name xmessage | head -1)
  echo "$1: cpu ticks in 60 s: $((b - a)); client list: $(xprop -root _NET_CLIENT_LIST | cut -c1-80); WM_STATE of the new window: $(xprop -id "$id" WM_STATE 2>&1 | tr '\n' ' ')"; kill $W
fi
kill -0 $C 2>/dev/null || echo "$1: compiz ended before it was told to"
kill -TERM $C; wait $C; rc=$?; sleep 0.5
echo "$1: rc=$rc $([ $rc -gt 128 ] && kill -l $((rc - 128))); manager: $(grep -v "_IceTrans" sm.log | tr '\n' ';')"
[ -n "$V" ] && { echo "$1: valgrind blocks with session.cpp or CompSession: $(grep -c 'CompSession\|session.cpp' vg.log), invalid accesses: $(grep -c 'Invalid read\|Invalid write\|Invalid free' vg.log)"; }
kill $X $M 2>/dev/null; exit 0
