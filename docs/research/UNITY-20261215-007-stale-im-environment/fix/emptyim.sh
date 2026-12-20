#!/bin/bash
# emptyim.sh - UNITY-20261215-007 on target2 (as mike over ssh, in the running Unity session): does an application
# take typed text normally when the input-method variables are set to the empty string (what the reconcile leaves in
# dbus-daemon's activation environment)? Starts pluma (GTK 3) and xterm (XIM) with GTK_IM_MODULE= QT_IM_MODULE=
# XMODIFIERS= CLUTTER_IM_MODULE= SDL_IM_MODULE=, types a word into each with xdotool, and reads it back: pluma saves
# its buffer to a file, xterm runs `cat > file`. Then the same with the variables absent, as the control, and with
# the session's own values (as compiz has them).
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
O=/tmp/t007; mkdir -p $O; rm -f $O/*
E="GTK_IM_MODULE= QT_IM_MODULE= XMODIFIERS= CLUTTER_IM_MODULE= SDL_IM_MODULE="
case_run() {  # case_run TAG ENVPREFIX
  t=$1; shift
  env -u GTK_IM_MODULE -u QT_IM_MODULE -u XMODIFIERS -u CLUTTER_IM_MODULE -u SDL_IM_MODULE "$@" xterm -T t007-$t -e sh -c "cat > $O/xterm-$t.txt" &
  x=$!; sleep 3
  w=$(xdotool search --name "^t007-$t\$" | head -1); xdotool windowactivate --sync $w; xdotool type --delay 60 "hello$t"; xdotool key Return ctrl+d; sleep 1
  env -u GTK_IM_MODULE -u QT_IM_MODULE -u XMODIFIERS -u CLUTTER_IM_MODULE -u SDL_IM_MODULE "$@" pluma --new-window $O/pluma-$t.txt &
  sleep 5
  w=$(xdotool search --name "pluma-$t" | head -1); xdotool windowactivate --sync $w; xdotool type --delay 60 "hello$t"; xdotool key ctrl+s; sleep 2; xdotool key ctrl+q; sleep 1
  echo "  $t: xterm read '$(cat $O/xterm-$t.txt 2>/dev/null)', pluma saved '$(cat $O/pluma-$t.txt 2>/dev/null)'"
  kill $x 2>/dev/null
}
echo "== emptyim $(date -u +%FT%TZ); mode $(grep -v '^#' ~/.xinputrc)"
case_run empty env $E
case_run absent env
# the session's own IM variables, as compiz has them (input through the session's input method)
case_run session env $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS|CLUTTER_IM_MODULE|SDL_IM_MODULE)=')
