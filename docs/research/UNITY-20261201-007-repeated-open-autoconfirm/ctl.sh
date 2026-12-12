#!/bin/bash
# ctl.sh STEP - UNITY-20261212-003 control on target2 (as mike over ssh): Unity's end-session dialog opened while the
# session's VT is inactive.
#   away    switch to the greeter, com.canonical.Unity.Session.RequestLogout, return 40 s later (activate, unlock)
#   state   versions, session manager, IsSessionRunning, LockedHint, keyboard focus, active window
#   ext0    an external org.gnome.SessionManager.Logout(0); then the state 15 s later
set -u
cp=$(pgrep -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
export XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
SID=$(loginctl show-user "$USER" -p Display --value)
cs() { pgrep -x cinnamon-sessio | head -1; }
state() {
  echo "  [$(date -u +%T)Z] unity $(dpkg-query -W -f='${Version}' unity); session manager $(cs || echo gone);" \
       "IsSessionRunning $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1);" \
       "Active $(loginctl show-session "$SID" -p Active --value); LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"
  echo "  focus: $(xdotool getwindowfocus getwindowname 2>&1 | tr '\n' ' '); active window: $(xdotool getactivewindow getwindowname 2>&1 | tr '\n' ' ')"
}
case $1 in
away)
  echo "== away at $(date -u +%FT%TZ), boot $(uptime -s), session manager age $(ps -o etimes= -p "$(cs)" | tr -d ' ') s"
  state
  dm-tool switch-to-greeter; sleep 5; echo "  switched away; Active $(loginctl show-session "$SID" -p Active --value)"
  timeout 30 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.RequestLogout 2>&1 | sed 's/^/  RequestLogout: /' &
  sleep 35; sudo loginctl activate "$SID"; sleep 2; sudo loginctl unlock-session "$SID"; sleep 6
  echo "  returned 40 s after the switch"; state ;;
state) state ;;
ext0)
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 0 > /dev/null 2>&1 &
  echo "  [$(date -u +%T)Z] external Logout(0)"; sleep 15; state ;;
esac
