#!/bin/sh
# crash loop: SIGKILL each new main PID as soon as it appears, until the unit stops restarting
export XDG_RUNTIME_DIR=/run/user/$(id -u)
U='app-unity\x2dindicator\x2dappearance@autostart.service'
st() { systemctl --user show "$U" -p ActiveState -p SubState -p MainPID -p NRestarts -p Result | tr '\n' ' '; echo; }
date -u; systemctl --user reset-failed "$U" 2>/dev/null; systemctl --user stop "$U"; systemctl --user start "$U"; sleep 2; st
last=0; kills=0; t0=$(date +%s)
while [ $(( $(date +%s) - t0 )) -lt 40 ]; do
  p=$(systemctl --user show "$U" -p MainPID --value)
  if [ "$p" != 0 ] && [ "$p" != "$last" ]; then kill -KILL "$p"; last=$p; kills=$((kills+1)); echo "$(date -u +%T.%N | cut -c1-12) kill $kills pid $p"; fi
  a=$(systemctl --user show "$U" -p ActiveState --value); [ "$a" = failed ] && break
  sleep 0.2
done
sleep 3; echo "final:"; st
journalctl --user -b --no-pager -o cat -u "$U" | grep -iE "start request repeated|Failed with result|Scheduled restart" | tail -4
echo "== session still running"
systemctl --user show unity-session.service -p ActiveState -p SubState -p NRestarts | tr '\n' ' '; echo
loginctl show-session $(loginctl list-sessions --no-legend | awk '$4=="seat0"{print $1}') -p State -p Active | tr '\n' ' '; echo
