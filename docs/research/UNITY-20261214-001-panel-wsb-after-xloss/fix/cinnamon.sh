#!/bin/bash
# cinnamon.sh start|check|back - UNITY-20261214-001, C's check of the drop-ins outside a Unity session, on target2 (as
# mike over ssh, sudo). unity-session's drop-ins live in /usr/lib/systemd/user and apply to every session of the user
# manager. The Cinnamon X11 session (already on Clean-2) is the other session type here.
#   start  a temporary lightdm drop-in /etc/lightdm/lightdm.conf.d/99-t001-cinnamon.conf (autologin-session=cinnamon),
#          then `systemctl restart lightdm`
#   check  once cinnamon is 60 s old: the session type; which covered units run and their RestartPreventExitStatus;
#          then an X loss (`systemctl restart lightdm`, which logs into Cinnamon again) and, from the journal since,
#          auto-restarts, start-limit-hit, stop-sigterm timeouts, and whether the next Cinnamon session came up
#   back   removes the drop-in and restarts lightdm into Unity
set -u
export XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C
F=/etc/lightdm/lightdm.conf.d/99-t001-cinnamon.conf
case $1 in
start)
  printf '[Seat:*]\nautologin-session=cinnamon\nuser-session=cinnamon\n' | sudo tee $F > /dev/null
  sudo systemctl restart lightdm
  ;;
check)
  until p=$(pgrep -u mike -x cinnamon | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
  echo "== cinnamon $(date -u +%FT%TZ): session $(tr '\0' '\n' < /proc/$p/environ | grep -E '^(XDG_CURRENT_DESKTOP|DESKTOP_SESSION)=' | tr '\n' ' '); unity-session $(dpkg-query -W -f='${Version}' unity-session); compiz running: $(pgrep -c -u mike -x compiz)"
  for u in bamfdaemon unity-panel-service unity-settings-daemon indicator-keyboard unity7; do
    echo "   $u: $(systemctl --user show -p ActiveState -p RestartPreventExitStatus "$u.service" | tr '\n' ' ')"
  done
  t0=$(date '+%F %T'); echo "   X loss (restart lightdm) at uptime $(cut -d' ' -f1 /proc/uptime)"
  sudo systemctl restart lightdm; sleep 15
  until p=$(pgrep -u mike -x cinnamon | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 30 ]; do sleep 5; done
  J=$(sudo journalctl _UID=1000 --since "$t0" --no-pager -o short-monotonic)
  echo "   next Cinnamon session up: cinnamon $p age $(ps -o etimes= -p $p | tr -d ' ') s"
  echo "   since the X loss: auto-restarts $(echo "$J" | grep -o -E '[^ ]+\.service: Scheduled restart' | sed 's/: Sch.*//' | sort | uniq -c | tr '\n' ' ')(none if empty); start-limit-hit $(echo "$J" | grep -c start-limit-hit); stop-sigterm timeouts $(echo "$J" | grep -c "stop-sigterm' timed out")"
  echo "   units that exited 1 at the X loss: $(echo "$J" | grep -o -E '[^ ]+\.service: Main process exited, code=exited, status=1' | sed 's/: Main.*//' | sort -u | tr '\n' ' ')"
  ;;
back)
  sudo rm -f $F; sudo systemctl restart lightdm
  ;;
esac
