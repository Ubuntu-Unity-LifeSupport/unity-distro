#!/bin/bash
# e010.sh CHECK FORM T RUNS [cold] - UNITY-20261017-010 on target-desktop in the Unity session (as mike over ssh).
# Epiphany ended with one SIGTERM, every run a fresh process with one window at start (session_state.xml removed,
# restore-session-policy crashed); stderr of every run kept in ~/s010/err/.
#   CHECK q: the "Set as Default Browser?" question open (http handler: a stand-in desktop entry), SIGTERM after T s
#   CHECK p: no question; Preferences in window 1, a new window, Preferences from window 2, Escape, Preferences
#            again (3 s apart, first after 8 s), alive after each, then SIGTERM (T unused)
#   FORM none:    no LD_PRELOAD at all
#        session: the session's own LD_PRELOAD (systemctl --user show-environment), unchanged
#   cold: sync and drop the page cache before each start
#   keep: restore-session-policy always and ~/s010/seed-session.xml (a saved session of three windows) copied to
#         session_state.xml before each start: epiphany restores three windows
# The session must not lock during the runs (idle-delay 0 set for them); apport's crash dialog is closed after
# each run.
# abort = exit 134 or a GLib "Bail out!"; up to 40 s to exit after one SIGTERM, then a second one is sent
set -u
check=$1; form=$2; T=$3; runs=$4; cold=${5:-warm}
sp=$(pgrep -x compiz | head -1)
mapfile -t envs < <(tr '\0' '\n' < /proc/$sp/environ | grep -v -E '^(UNITY_GTK4_MENU_[A-Z]+|LD_PRELOAD)=')
export $(printf '%s\n' "${envs[@]}" | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
G() { env -i "${envs[@]}" "$@"; }
case $form in
  none)    pre= ;;
  session) pre=$(G systemctl --user show-environment | sed -n 's/^LD_PRELOAD=//p' | sed "s/^\$'\(.*\)'$/\1/") ;;
esac
if [ $check = q ]; then ask=true; else ask=false; fi
G gsettings set org.gnome.Epiphany ask-for-default $ask
if [ $cold = keep ]; then G gsettings set org.gnome.Epiphany restore-session-policy always; else G gsettings set org.gnome.Epiphany restore-session-policy crashed; fi
mkdir -p ~/s010/err
echo "== $check $form T=$T $cold at $(date -u +%FT%TZ); LD_PRELOAD='$pre'; ask-for-default $ask; http handler: $(G gio mime x-scheme-handler/http 2>&1 | head -1 | sed 's/.*: //')"
c0=$(ls /var/crash 2>/dev/null | grep -c epiphany); ab=0
# windows from _NET_CLIENT_LIST via xprop, in wmctrl -l -p layout (id desktop pid host name); windows that are gone
# are skipped (wmctrl aborts on them with BadWindow)
wml() { local id pid n; for id in $(xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do pid=$(xprop -id $id _NET_WM_PID 2> /dev/null | grep -o "[0-9]*$") || continue; n=$(xprop -id $id _NET_WM_NAME 2> /dev/null | sed -e "s/^[^\"]*\"//" -e "s/\"$//"); echo "$id 0 ${pid:-0} host $n"; done; }
term() {
  kill -TERM $p 2> /dev/null
  for i in $(seq 80); do kill -0 $p 2> /dev/null || break; sleep 0.5; done
  if kill -0 $p 2> /dev/null; then
    second=" (alive 40 s after one SIGTERM, second terminate sent)"; kill -TERM $p
    for i in $(seq 20); do kill -0 $p 2> /dev/null || break; sleep 0.5; done
    kill -0 $p 2> /dev/null && kill -KILL $p
  else
    second=""
  fi
  wait $p; rc=$?
  sleep 2; for a in $(pgrep -x apport-gtk); do kill $a; done
}
for r in $(seq 1 $runs); do
  pkill -x epiphany; for i in $(seq 30); do pgrep -x epiphany > /dev/null || break; sleep 1; done
  rm -f ~/.local/share/epiphany/session_state.xml ~/.local/share/epiphany/session_state.xml~
  [ $cold = keep ] && cp ~/s010/seed-session.xml ~/.local/share/epiphany/session_state.xml
  [ $cold = cold ] && { sync; echo 3 | sudo tee /proc/sys/vm/drop_caches > /dev/null; }
  e=~/s010/err/$check-$form-$T-$cold-$(date -u +%H%M%S)-$r.err
  env -i "${envs[@]}" LD_PRELOAD="$pre" epiphany > $e 2>&1 & p=$!
  if [ $check = q ]; then
    sleep $T
    l=$(wml); [ "$l" = WMCTRL-FAILED ] && wf=" (wmctrl failed)" || wf=""
    q=$(echo "$l" | awk -v p=$p '$3 == p' | grep -c "по умолчанию")
    w=$(echo "$l" | awk -v p=$p '$3 == p' | wc -l)
    term
    res="windows $w, question windows $q$wf"
  else
    sleep 8; steps=""
    for s in "prefs-1:preferences" "new-window:new-window" "prefs-2:preferences" "esc:Escape" "prefs-again:preferences"; do
      if [ ${s#*:} = Escape ]; then xdotool key Escape; else G gapplication action org.gnome.Epiphany ${s#*:} 2> /dev/null; fi
      sleep 3
      steps="$steps ${s%%:*}=$(kill -0 $p 2>/dev/null && echo alive || echo GONE)"
      if [ ${s%%:*} = new-window ]; then
        w2=$(wml | awk -v p=$p '$3 == p' | grep -v 'Параметры$' | tail -1 | cut -d' ' -f1)
        [ -n "$w2" ] && xdotool windowactivate --sync $((w2)) 2> /dev/null; sleep 1
      fi
    done
    term
    res="steps$steps"
  fi
  a=""; if [ $rc = 134 ] || grep -q "Bail out!" $e; then ab=$((ab + 1)); a=" ABORT"; fi
  echo "run $r: $res; exit $rc$a$second; $(basename $e)"
  grep -E "CRITICAL|ERROR" $e | grep -v "Bail out" | head -2 | cut -c1-170 | sed 's/^/    /'
done
echo "== $check $form T=$T $cold: $ab of $runs aborted; new epiphany crash files $(( $(ls /var/crash 2>/dev/null | grep -c epiphany) - c0 ))"
