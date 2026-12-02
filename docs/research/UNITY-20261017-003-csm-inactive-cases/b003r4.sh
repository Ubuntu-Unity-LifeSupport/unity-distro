#!/bin/bash
# b003r4.sh STEP - UNITY-20261017-003: the lock-screen power menu (indicator-session "power-off") with Unity locked,
# with and without an application's logout inhibitor. The menu item is activated over D-Bus with the same action the
# menu sends (org.gtk.Actions.Activate "power-off" on indicator-session); the confirmation is given with the vbox
# keyboard from builder. Ordinary use only.
#   prep inhibit|none:  optionally inhibit-hold.py (flags 1, logout), then loginctl lock-session; state printed
#   menu:               activate "power-off"; state printed (a dialog, a logind call?)
#   state:              the session, its LockedHint, logind inhibitors, the session manager's inhibitors
set -u
session_env() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
}
SID=$(loginctl show-user mike -p Display --value)
state() {
  echo "  [$(cut -d' ' -f1 /proc/uptime)] $1: Active $(loginctl show-session $SID -p Active --value) LockedHint $(loginctl show-session $SID -p LockedHint --value)"
  echo "    session manager inhibitors: $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.GetInhibitors 2>&1)"
  echo "    logind inhibitors of mike:"; systemd-inhibit --list --no-legend 2>/dev/null | grep -E " 1000 " | sed 's/^/      /'
}
session_env
case $1 in
prep)
  echo "== prep $2 at $(date -u +%FT%TZ), boot $(uptime -s); $(dpkg-query -W -f='${Package} ${Version}  ' indicator-session cinnamon-session unity)"
  echo "  suppress-logout-restart-shutdown: $(gsettings get com.canonical.indicator.session suppress-logout-restart-shutdown 2>&1)"
  if [ "$2" = inhibit ]; then
    nohup /usr/bin/python3 ~/b003/inhibit-hold.py 900 > /tmp/b003-ih.txt 2>&1 < /dev/null &
    sleep 3; echo "  inhibit-hold: $(head -1 /tmp/b003-ih.txt)"
  fi
  loginctl lock-session "$SID"; sleep 4
  state "locked"
  ;;
menu)
  echo "== menu at $(date -u +%FT%TZ)"
  gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.Activate power-off '[]' '{}' 2>&1 | sed 's/^/  gdbus: /'
  sleep 3
  state "after power-off activated"
  journalctl -b --no-pager -q -o short-monotonic --since "-1min" | grep -i -E "indicator-session|logind|PowerOff|power-off|inhibit|unity" | sed 's/^/  /' | tail -10
  ;;
state)
  state "${2:-now}"
  ;;
esac
