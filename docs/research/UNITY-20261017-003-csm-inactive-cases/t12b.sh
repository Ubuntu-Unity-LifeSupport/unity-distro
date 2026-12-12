#!/bin/bash
# t12b.sh STEP [ARG] - UNITY-20261017-003 part 2, the timing and dialog cases of cinnamon-session +unity12 on target2
# (as mike over ssh), after t12.sh setup. Passive observation as in t12.sh (journal with --debug, dbus-monitor on the
# shell's dialog); ordinary use only. The logout requests hold an application's logout inhibitor (inhibit-hold.py),
# so each needs the dialog. Every open dialog is closed with Escape (XTEST).
#   settle D   T13: Unity's lock, unlock, the request D s after the unlock: deferred until settled, then the dialog
#   t16        T16: a request 0.5 s after an unlock, cancelled by an XSMP client's user before the session settles;
#              a second request 10 s later gets the dialog
#   t5         T5: light-locker stopped, switched away, the request; `loginctl activate` 10 s later, Unity's lock
#              comes up about 1.2 s after; compiz answers in that window: no Open, cancelled as locked
#   t6         T6: light-locker, switched away, the request; activate and unlock 10 s later: the dialog about 3 s after
#              the unlock, without waiting for the grace period to end
#   t7a        T7a: the dialog opened in front, light-locker switches away, the inhibitor released; nothing happens
#              while away; return and unlock: decided again 3 s later
#   t7b        T7b: the dialog opened in front, Unity's lock: Unity cancels its request, logged with the requester
#   t12        T12: the power key (xdotool key XF86PowerOff) unlocked, then under Unity's lock
#   t15        T15: the dialog opened in front, then `unity --replace`: cancelled as gone
set -u
P=~/p1/u12
cs_pid() {
  for p in $(pgrep -x -u "$(id -u)" cinnamon-sessio); do
    tr '\0' ' ' < /proc/$p/cmdline | grep -q -- '--session=unity' && { echo $p; return; }
  done
}
cp=$(pgrep -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
export XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
CS=$(cs_pid); SID=$(loginctl show-user "$USER" -p Display --value); T0=$(date +%s)
up() { cut -d' ' -f1 /proc/uptime; }
mark() { echo "  [$(up) s, $(date -u +%T.%2N)Z] $1"; }
state() { echo "Active $(loginctl show-session "$SID" -p Active --value) LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"; }
dialogs() { echo "dialog windows: $(xdotool search --name '^SessionManager$' 2>/dev/null | xargs echo); running: $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"; }
inhibit() { nohup /usr/bin/python3 $P/inhibit-hold.py 900 1 > /tmp/t12b-inh.txt 2>&1 < /dev/null & INH=$!; sleep 2; mark "inhibit-hold: $(head -1 /tmp/t12b-inh.txt)"; }
uninhibit() { kill $INH 2>/dev/null; sleep 1; mark "inhibit-hold ended"; }
logout0() { mark "Logout(0)"; gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 0 2>&1 | sed 's/^/    /'; }
dlgcancel() { mark "dialog interface Cancel"; gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.cinnamon.SessionManager.EndSessionDialog.Cancel 2>&1 | sed 's/^/    /'; }
ulock() {   # Unity's lock (light-locker stopped), retried once if LockedHint did not come
  for p in $(pgrep -x light-locker); do kill $p; done
  sudo loginctl lock-session "$SID"; sleep 6
  [ "$(loginctl show-session "$SID" -p LockedHint --value)" = yes ] || { mark "not locked yet, lock-session again"; sudo loginctl lock-session "$SID"; sleep 6; }
  mark "locked: $(state)"
}
escape() { mark "Escape"; xdotool key Escape; sleep 2; mark "$(dialogs)"; }
monitor() { nohup dbus-monitor --session "interface='org.gnome.SessionManager.EndSessionDialog'" "type='signal',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='org.gnome.Shell'" > /tmp/t12b-$1.dbus 2>&1 < /dev/null & MON=$!; sleep 1; }
finish() {
  kill $MON 2>/dev/null; kill ${INH:-} 2>/dev/null; sleep 1
  echo "-- the shell's dialog and name on the session bus (time: dbus-monitor's epoch seconds)"
  grep -E "member=(Open|Close|Canceled|ConfirmedLogout|ConfirmedShutdown|ConfirmedReboot|Closed|NameOwnerChanged)" /tmp/t12b-$1.dbus | sed -E 's/^.*time=([0-9.]+).*(member=[A-Za-z]+).*$/  \1 \2/'
  echo "-- journal, cinnamon-session"
  journalctl --user -b --no-pager -q -o short-monotonic --since "@$T0" -t cinnamon-session \
    | grep -E "Cancelling the|cancelled the|requested by|the user is|deferring|deciding the end-session|nobody is in front|Failed to open|Requesting the shell|Shell end-session dialog|ending phase|Every client|presence changed while|went away" \
    | sed -E 's/cinnamon-session-binary\[[0-9]+\]: //; s/^/  /' | tail -40
}
echo "== t12b $1 ${2:-} at $(date -u +%FT%TZ), boot $(uptime -s); $(dpkg-query -W -f='cinnamon-session ${Version}' cinnamon-session); cs $CS age $(ps -o etimes= -p $CS | tr -d ' ') s; $(state)"
case $1 in
settle)
  monitor settle; inhibit
  ulock
  sudo loginctl unlock-session "$SID"; mark "unlock-session"
  sleep $2; logout0
  for i in 1 2 3 4 5 6 7 8; do sleep 0.5; mark "$(state); $(dialogs)"; done
  escape; finish settle ;;
t16)
  # the cancel comes from an XSMP client whose user cancels the logout (xsmp-refuse interact-cancel): its
  # InteractRequest 0.3 s after the query, InteractDone(cancel=True) 0.3 s after the grant
  monitor t16; inhibit
  ( cd $P && SESSION_MANAGER=$(tr '\0' '\n' < /proc/$cp/environ | sed -n 's/^SESSION_MANAGER=//p') nohup ./xsmp-refuse interact-cancel 0.3 0.3 > /tmp/t12b-xsmp.txt 2>&1 < /dev/null & echo $! > /tmp/t12b-xsmp.pid )
  sleep 2; mark "xsmp-refuse: $(head -1 /tmp/t12b-xsmp.txt)"
  ulock
  sudo loginctl unlock-session "$SID"; mark "unlock-session"
  sleep 0.5; logout0; sleep 1.5; mark "$(dialogs)"
  kill $(cat /tmp/t12b-xsmp.pid) 2>/dev/null; sleep 1; echo "-- xsmp-refuse"; sed 's/^/    /' /tmp/t12b-xsmp.txt
  sleep 10; logout0; sleep 3; mark "$(dialogs)"
  escape; finish t16 ;;
t5)
  monitor t5; inhibit
  for p in $(pgrep -x light-locker); do kill $p; done; mark "light-locker running: $(pgrep -x light-locker | xargs echo)"
  dm-tool switch-to-greeter; sleep 5; mark "switched away: $(state)"
  logout0; sleep 10
  sudo loginctl activate "$SID"; mark "activate"
  for i in 1 2 3 4 5 6 7 8; do sleep 0.5; mark "$(state); $(dialogs)"; done
  sleep 3; mark "$(state); $(dialogs)"
  sudo loginctl unlock-session "$SID"; sleep 5; mark "unlocked: $(state); $(dialogs)"
  escape; finish t5 ;;
t6)
  monitor t6; inhibit
  dm-tool switch-to-greeter; sleep 5; mark "switched away: $(state)"
  logout0; sleep 10
  sudo loginctl activate "$SID"; sleep 1; sudo loginctl unlock-session "$SID"; mark "activate, unlock: $(state)"
  for i in 1 2 3 4 5 6 7 8 9 10; do sleep 0.5; mark "$(state); $(dialogs)"; done
  escape; finish t6 ;;
t7a)
  monitor t7a
  pgrep -x light-locker > /dev/null || { setsid nohup light-locker > /tmp/t12b-ll.log 2>&1 < /dev/null & sleep 3; }
  mark "light-locker running: $(pgrep -x light-locker | xargs echo)"
  inhibit
  logout0; sleep 3; mark "in front: $(dialogs)"
  dm-tool switch-to-greeter; sleep 5; mark "switched away: $(state)"
  uninhibit; sleep 20; mark "away 20 s after the inhibitor ended: $(state); $(dialogs)"
  sudo loginctl activate "$SID"; sleep 1; sudo loginctl unlock-session "$SID"; mark "activate, unlock: $(state)"
  for i in 1 2 3 4 5 6 7 8 9 10; do sleep 0.5; mark "$(state); $(dialogs)"; done
  escape; finish t7a ;;
t7b)
  monitor t7b; inhibit
  logout0; sleep 3; mark "in front: $(dialogs)"
  ulock; mark "$(dialogs)"
  sudo loginctl unlock-session "$SID"; sleep 5; mark "unlocked: $(state); $(dialogs)"
  finish t7b ;;
t12)
  monitor t12
  for i in 1 2 3; do [ "$(loginctl show-session "$SID" -p LockedHint --value)" = no ] && break; sudo loginctl unlock-session "$SID"; sleep 4; done
  sleep 4; mark "before the key: $(state)"
  mark "XF86PowerOff, unlocked"; xdotool key XF86PowerOff; sleep 4; mark "$(state); $(dialogs)"
  escape
  ulock
  mark "XF86PowerOff, under Unity's lock"; xdotool key XF86PowerOff; sleep 4; mark "$(state); $(dialogs)"
  sudo loginctl unlock-session "$SID"; sleep 4; mark "unlocked: $(state); $(dialogs)"
  finish t12 ;;
t15)
  monitor t15; inhibit
  logout0; sleep 3; mark "in front: $(dialogs)"
  mark "unity --replace"; setsid nohup unity --replace > /tmp/t12b-unity-replace.log 2>&1 < /dev/null &
  sleep 25; mark "$(state); $(dialogs); compiz $(pgrep -x compiz | xargs echo)"
  sleep 5; logout0; sleep 4; mark "a new request: $(dialogs)"
  escape; finish t15 ;;
esac
