#!/bin/bash
# segv.sh - UNITY-20261214-001 DC test 4 / C's check, on target2 (as mike over ssh) in a normal session at least 60 s
# old: for each covered unit, an ordinary kill -SEGV of its main process, then after 8 s the unit's NRestarts before and
# after, its state and new main PID. With RestartPreventExitStatus=1 a crash by signal must still be restarted.
set -u
export XDG_RUNTIME_DIR=/run/user/1000
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
echo "== segv $(date -u +%FT%TZ) boot $(uptime -s); unity-session $(dpkg-query -W -f='${Version}' unity-session)"
for u in bamfdaemon unity-panel-service unity-settings-daemon indicator-keyboard 'app-unity\x2dindicator\x2dappearance@autostart' 'app-nemo\x2dunity\x2dautostart@autostart'; do
  s="$u.service"
  n0=$(systemctl --user show -p NRestarts --value "$s"); m0=$(systemctl --user show -p MainPID --value "$s")
  if [ "$m0" = 0 ]; then echo "   $s: not running (MainPID 0), skipped"; continue; fi
  kill -SEGV "$m0"; sleep 8
  echo "   $s: pid $m0 SEGV -> NRestarts $n0 -> $(systemctl --user show -p NRestarts --value "$s"), $(systemctl --user show -p ActiveState --value "$s"), new MainPID $(systemctl --user show -p MainPID --value "$s")"
done
