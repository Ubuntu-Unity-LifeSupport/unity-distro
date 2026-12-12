#!/bin/bash
# m3.sh STEP - UNITY-20261212-003 measurement on target2 (as mike over ssh). Unity's end-session dialog opened with
# the session's VT active (fg), opened while it is inactive (away), and opened in the foreground followed by a lock and
# unlock (lockfg). Each step traces compiz's X grabs and input focus (grabs.bt, passive uprobes), records the
# "SessionManager" input window, the X focus and whether another client can take the keyboard/pointer (grabtest.py),
# then presses Escape (XTEST) and records whether the dialog went away. Outputs in ~/p1. One step per cold boot.
set -u
P=~/p1
cp=$(pgrep -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
export XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
SID=$(loginctl show-user "$USER" -p Display --value)
cs() { pgrep -x cinnamon-sessio | head -1; }
dlg() {
  local w; w=$(xdotool search --name '^SessionManager$' 2>/dev/null | tr '\n' ' ')
  echo "  SessionManager windows: ${w:-none}"
  for i in $w; do xwininfo -id "$i" | grep -E 'Map State|Absolute upper-left|Width|Height|Override' | tr -s ' ' | tr '\n' ';' | sed 's/^/    /'; echo; done
}
state() {
  echo "  [$(date -u +%T)Z] unity $(dpkg-query -W -f='${Version}' unity); session manager $(cs || echo gone);" \
       "Active $(loginctl show-session "$SID" -p Active --value); LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"
  echo "  focus: $(xdotool getwindowfocus 2>&1) $(xdotool getwindowfocus getwindowname 2>&1 | tr '\n' ' '); active: $(xprop -root _NET_ACTIVE_WINDOW | cut -d'#' -f2)"
  dlg; /usr/bin/python3 $P/grabtest.py 2>&1
}
bt_start() {
  sudo bpftrace -B line $P/grabs.bt > $P/bt-$1.txt 2>&1 &
  for i in $(seq 60); do grep -q '^tracing from' $P/bt-$1.txt && break; sleep 1; done
  BT=$(pidof bpftrace); echo "  bpftrace pid $BT: $(head -2 $P/bt-$1.txt | tr '\n' ' ')"; sleep 1
}
bt_stop() { sleep 1; sudo kill -INT "$BT"; sleep 2; echo "  bt lines $(wc -l < $P/bt-$1.txt)"; }
req() { timeout 30 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.RequestLogout 2>&1 | sed 's/^/  RequestLogout: /' & }
escape() { echo "  -- Escape at $(date -u +%T)Z"; xdotool key Escape; sleep 3; state; }
echo "== $1 at $(date -u +%FT%TZ), boot $(uptime -s), session manager age $(ps -o etimes= -p "$(cs)" | tr -d ' ') s"
case $1 in
fg)
  bt_start fg; state
  echo "  -- RequestLogout (foreground) at $(date -u +%T)Z"; req; sleep 5; state
  escape; bt_stop fg ;;
away)
  bt_start away; state
  dm-tool switch-to-greeter; sleep 5; echo "  switched away at $(date -u +%T)Z; Active $(loginctl show-session "$SID" -p Active --value); LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"
  req; sleep 35
  echo "  -- activate at $(date -u +%T)Z"; sudo loginctl activate "$SID"; sleep 2
  echo "  -- unlock-session at $(date -u +%T)Z"; sudo loginctl unlock-session "$SID"; sleep 6
  echo "  returned 40 s after the switch"; state
  escape; bt_stop away ;;
awayenter)
  # as away, then Enter on the focused button (Log Out): the session must end
  bt_start awayenter; state
  dm-tool switch-to-greeter; sleep 5; echo "  switched away at $(date -u +%T)Z; Active $(loginctl show-session "$SID" -p Active --value); LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"
  req; sleep 35
  echo "  -- activate at $(date -u +%T)Z"; sudo loginctl activate "$SID"; sleep 2
  echo "  -- unlock-session at $(date -u +%T)Z"; sudo loginctl unlock-session "$SID"; sleep 6
  echo "  returned 40 s after the switch"; state
  echo "  -- Enter at $(date -u +%T)Z"; xdotool key Return; sleep 12
  echo "  session after Enter: $(loginctl show-session "$SID" -p State --value 2>&1); session manager $(cs || echo gone)"
  bt_stop awayenter ;;
awaygreeter)
  # as away, but the return is a real login at the greeter (typed from outside); waits up to 5 min for it
  bt_start awaygreeter; state
  dm-tool switch-to-greeter; sleep 5; echo "  switched away at $(date -u +%T)Z; Active $(loginctl show-session "$SID" -p Active --value); LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"
  req
  for i in $(seq 300); do [ "$(loginctl show-session "$SID" -p Active --value)" = yes ] && [ "$(loginctl show-session "$SID" -p LockedHint --value)" = no ] && break; sleep 1; done
  echo "  returned through the greeter at $(date -u +%T)Z"; sleep 3; state
  escape; bt_stop awaygreeter ;;
awaykeys)
  # as away, but the return is Ctrl+Alt+F<session VT> pressed at the greeter (sent from outside); then waits up to
  # 3 min for the session to be active and unlocked, recording what it sees on the way
  bt_start awaykeys; state
  dm-tool switch-to-greeter; sleep 5; echo "  switched away at $(date -u +%T)Z; Active $(loginctl show-session "$SID" -p Active --value); LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"
  req
  for i in $(seq 180); do [ "$(loginctl show-session "$SID" -p Active --value)" = yes ] && break; sleep 1; done
  echo "  session active again at $(date -u +%T)Z; LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"; sleep 8; state
  for i in $(seq 180); do [ "$(loginctl show-session "$SID" -p Active --value)" = yes ] && [ "$(loginctl show-session "$SID" -p LockedHint --value)" = no ] && break; sleep 1; done
  echo "  active and unlocked at $(date -u +%T)Z"; sleep 3; state
  escape; bt_stop awaykeys ;;
hold)
  # another client (grabtest hold 30) holds both grabs when the dialog opens in the foreground; it lets go after 30 s
  bt_start hold; state
  /usr/bin/python3 $P/grabtest.py hold 30 > $P/hold.txt 2>&1 & sleep 2
  echo "  -- RequestLogout (foreground, grabs held by grabtest) at $(date -u +%T)Z"; req; sleep 36
  sed 's/^/  /' $P/hold.txt; state
  escape; bt_stop hold ;;
lockfg)
  bt_start lockfg; state
  echo "  -- RequestLogout (foreground) at $(date -u +%T)Z"; req; sleep 5; state
  echo "  -- lock-session at $(date -u +%T)Z"; sudo loginctl lock-session "$SID"; sleep 8; state
  echo "  -- unlock-session at $(date -u +%T)Z"; sudo loginctl unlock-session "$SID"; sleep 6; state
  escape; bt_stop lockfg ;;
esac
