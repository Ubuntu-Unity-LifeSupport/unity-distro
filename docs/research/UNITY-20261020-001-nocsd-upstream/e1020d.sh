#!/bin/bash
# e1020d.sh CHECK FORM [RUNS] - e1020c.sh but the session kept (restore-session-policy always, session_state.xml
# not removed), so epiphany starts with the windows the previous run left.
# (e1020c.sh: e1020.sh with: session_state.xml removed before each run and restore-session-policy
# crashed (one window at start); windows listed with wmctrl (managed toplevels only); the preferences window's parent
# recorded after prefs-1 and prefs-2; FORM ours = the session order with the packaged gtk-nocsd 4.8-1+unity6.
# (e1020.sh CHECK FORM [RUNS]) - UNITY-20261020-001 on target-desktop in the Unity session (as mike over ssh): epiphany's
# dialogs with a GTK-NoCSD build preloaded; every run a fresh epiphany on a warm system (B's dlg.sh of
# UNITY-20261019-001, plus the transient check and a single-SIGTERM check).
#   CHECK 029: the "Set as Default Browser?" question open (http handler: a stand-in desktop entry), SIGTERM after
#              15 s; exit within 40 s of ONE SIGTERM; abort = exit 134 or a GLib "Bail out!", or "second terminate needed"
#   CHECK 031: no question; Preferences in window 1, a new window, Preferences from window 2, Escape, Preferences
#              again (3 s apart), alive after each; after "prefs-2" the preferences window's WM_TRANSIENT_FOR; SIGTERM
#   FORM fix:     1020-001 HEAD (32baba5) alone
#        fix-ses: the session order with it (/usr/$LIB/libunity-gtk4-menu.so.0 first)
#        base:    GTK-NoCSD 8e3e956 alone (control)
#        none:    no preload (control)
set -u
check=$1; form=$2; runs=${3:-5}
L=/usr/lib/x86_64-linux-gnu
case $form in
  fix)     pre=$L/libgtk-nocsd-a1020-r2.so.0 ;;
  fix-ses) pre='/usr/$LIB/libunity-gtk4-menu.so.0':$L/libgtk-nocsd-a1020-r2.so.0 ;;
  base)    pre=$L/libgtk-nocsd-a1020-base.so.0 ;;
  ours)    pre='/usr/$LIB/libunity-gtk4-menu.so.0:/usr/$LIB/libgtk-nocsd.so.0' ;;
  none)    pre= ;;
esac
sp=$(pgrep -x compiz | head -1)
mapfile -t envs < <(tr '\0' '\n' < /proc/$sp/environ | grep -v -E '^(UNITY_GTK4_MENU_[A-Z]+|LD_PRELOAD)=')
export $(printf '%s\n' "${envs[@]}" | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
G() { env -i "${envs[@]}" "$@"; }
if [ $check = 029 ]; then ask=true; else ask=false; fi
G gsettings set org.gnome.Epiphany ask-for-default $ask
G gsettings set org.gnome.Epiphany restore-session-policy always
echo "== $check $form at $(date -u +%FT%TZ); LD_PRELOAD=$pre; ask-for-default $ask; http handler: $(G gio mime x-scheme-handler/http 2>&1 | head -1 | sed 's/.*: //')"
c0=$(ls /var/crash 2>/dev/null | grep -c epiphany); ab=0
wins() { wmctrl -l -p 2>/dev/null | awk -v p=$p '$3 == p { id = $1; $1 = $2 = $3 = $4 = ""; sub(/^ +/, ""); print id ":" $0 }' | while IFS=: read -r id n; do echo "$((id)):$n"; done; }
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
}
for r in $(seq 1 $runs); do
  pkill -x epiphany; for i in $(seq 30); do pgrep -x epiphany > /dev/null || break; sleep 1; done
  env -i "${envs[@]}" LD_PRELOAD="$pre" epiphany > /tmp/e1020-$check-$form-$r.err 2>&1 & p=$!
  if [ $check = 029 ]; then
    sleep 15
    q=$(wmctrl -l -p 2>/dev/null | awk -v p=$p '$3 == p' | grep -c "по умолчанию")
    term
    echo "run $r: question windows $q; exit $rc$([ $rc = 134 ] && echo ' (SIGABRT)')$second"
  else
    sleep 8; steps=""; tr=""
    for s in "prefs-1:preferences" "new-window:new-window" "prefs-2:preferences" "esc:Escape" "prefs-again:preferences"; do
      if [ ${s#*:} = Escape ]; then xdotool key Escape; else G gapplication action org.gnome.Epiphany ${s#*:} 2> /dev/null; fi
      sleep 3
      steps="$steps ${s%%:*}=$(kill -0 $p 2>/dev/null && echo alive || echo GONE)"
      if [ ${s%%:*} = new-window ]; then
        w2=$(wins | grep -v ':Параметры$' | tail -1 | cut -d: -f1)
        xdotool windowactivate --sync $w2 2> /dev/null; sleep 1
      fi
      if [ ${s%%:*} = prefs-1 ] && kill -0 $p 2> /dev/null; then
        w1=$(wins | grep -v ':Параметры$' | cut -d: -f1 | xargs)
        pw=$(wins | grep ':Параметры$' | cut -d: -f1 | tail -1)
        t=$( [ -n "$pw" ] && xprop -id $pw WM_TRANSIENT_FOR 2> /dev/null | grep -o '0x[0-9a-f]*')
        tr=" after prefs-1: main windows $(printf '0x%x ' $w1)prefs transient for ${t:-none};"
      fi
      if [ ${s%%:*} = prefs-2 ] && kill -0 $p 2> /dev/null; then
        pw=$(wins | grep ':Параметры$' | cut -d: -f1 | tail -1)
        t=$( [ -n "$pw" ] && xprop -id $pw WM_TRANSIENT_FOR 2> /dev/null | grep -o '0x[0-9a-f]*')
        tr="$tr after prefs-2: prefs window ${pw:-none} transient for ${t:-none}; window 2 $(printf '0x%x' ${w2:-0}); main windows $(wins | grep -v ':Параметры$' | cut -d: -f1 | xargs printf '0x%x ')"
      fi
    done
    term
    echo "run $r:$steps;$tr; exit $rc$([ $rc = 134 ] && echo ' (SIGABRT)')$second"
  fi
  if [ $rc = 134 ] || grep -q "Bail out!" /tmp/e1020-$check-$form-$r.err; then ab=$((ab + 1)); fi
  grep -E "CRITICAL|ERROR" /tmp/e1020-$check-$form-$r.err | head -2 | cut -c1-180 | sed 's/^/    /'
done
echo "== $check $form: $ab of $runs aborted; new epiphany crash files $(( $(ls /var/crash 2>/dev/null | grep -c epiphany) - c0 ))"
