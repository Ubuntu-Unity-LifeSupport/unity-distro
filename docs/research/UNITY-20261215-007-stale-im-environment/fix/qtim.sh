#!/bin/bash
# qtim.sh - UNITY-20261215-007 on target2 (as mike over ssh, in the running Unity session), test-only: does a Qt
# application (featherpad, installed test-only) take typed text with QT_IM_MODULE empty, as with it absent? Starts
# featherpad on a new file in each case, types a word with xdotool, saves with Ctrl+S and quits, then reads the file.
# The other session variables are left as the session has them; only QT_IM_MODULE is set empty or removed.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XMODIFIERS|GTK_IM_MODULE)=')
O=/tmp/t007q; mkdir -p $O; rm -f $O/*
run() {  # run TAG ENV...
  t=$1; shift
  : > $O/fp-$t.txt
  env -u QT_IM_MODULE "$@" featherpad $O/fp-$t.txt >/dev/null 2>&1 &
  sleep 5
  w=$(xdotool search --onlyvisible --name "fp-$t" | head -1); xdotool windowactivate --sync $w; sleep 0.5
  xdotool type --delay 80 "hello$t"; sleep 0.5; xdotool key ctrl+s; sleep 1.5; xdotool key ctrl+q; sleep 1
  pkill -u mike -x featherpad 2>/dev/null
  echo "  $t: saved '$(cat $O/fp-$t.txt 2>/dev/null)'"
}
echo "== qtim $(date -u +%FT%TZ); mode $(grep -v '^#' ~/.xinputrc); featherpad $(dpkg-query -W -f='${Version}' featherpad); ibus-daemon $(pgrep -u mike -x ibus-daemon | head -1); session XMODIFIERS=${XMODIFIERS:-<unset>}"
run empty env QT_IM_MODULE=
run absent env
