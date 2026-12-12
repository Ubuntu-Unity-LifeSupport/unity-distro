#!/bin/sh
# UNITY-20261212-005: restart drop-ins of unity-session +unity3 (run as mike over ssh in the Unity session)
export XDG_RUNTIME_DIR=/run/user/$(id -u)
st() { systemctl --user show "$1" -p ActiveState -p SubState -p MainPID -p NRestarts -p Result | tr '\n' ' '; echo; }
UNITS='app-a11y\x2dprofile\x2dmanager\x2dindicator\x2dautostart@autostart.service app-nemo\x2dunity\x2dautostart@autostart.service app-onboard\x2dautostart@autostart.service app-unity\x2dindicator\x2dappearance@autostart.service'
date -u
echo "== drop-ins and login state"
for u in $UNITS; do echo "$u"; systemctl --user cat "$u" | grep -E '^# .*50-unity-restart|^Restart'; st "$u"; done
echo "== SIGKILL to the main PID: expect a new PID, NRestarts=1"
for u in $UNITS; do
  p=$(systemctl --user show "$u" -p MainPID --value); kill -KILL "$p"; sleep 4
  echo "$u killed $p ->"; st "$u"; done
echo "== SIGTERM (a clean signal for Restart=on-failure): expect no restart"
for u in $UNITS; do
  p=$(systemctl --user show "$u" -p MainPID --value); kill -TERM "$p"; sleep 4
  echo "$u term $p ->"; st "$u"; done
echo "== crash loop, unity-indicator-appearance only: start it again, then SIGKILL until the start limit"
U='app-unity\x2dindicator\x2dappearance@autostart.service'
systemctl --user show "$U" -p StartLimitBurst -p StartLimitIntervalUSec | tr '\n' ' '; echo
systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user start "$U"; sleep 3; st "$U"
for i in 1 2 3 4 5 6 7 8; do
  p=$(systemctl --user show "$U" -p MainPID --value)
  [ "$p" = 0 ] && { echo "round $i: no main PID"; break; }
  kill -KILL "$p"; sleep 1.5; echo "round $i killed $p -> $(st "$U")"; done
sleep 3; echo "final:"; st "$U"
echo "== session still running"
systemctl --user show unity-session.service -p ActiveState -p SubState -p NRestarts | tr '\n' ' '; echo
loginctl show-session $(loginctl list-sessions --no-legend | awk '$4=="seat0"{print $1}') -p State -p Active | tr '\n' ' '; echo
systemctl --user --failed --no-legend --plain
