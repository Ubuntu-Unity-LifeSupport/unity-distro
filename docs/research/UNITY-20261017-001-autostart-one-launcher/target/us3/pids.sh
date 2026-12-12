#!/bin/sh
# PIDs of the processes the running-session upgrade must not touch
export XDG_RUNTIME_DIR=/run/user/$(id -u)
date -u
echo "usd $(systemctl --user show unity-settings-daemon.service -p MainPID --value)"
echo "csm $(systemctl --user show unity-session.service -p MainPID --value)"
echo "ll $(ps -eo pid=,args= | awk '$2 ~ /(^|\/)light-locker$/ {print $1}' | tr '\n' ' ')"
for u in 'app-a11y\x2dprofile\x2dmanager\x2dindicator\x2dautostart@autostart.service' 'app-nemo\x2dunity\x2dautostart@autostart.service' \
         'app-onboard\x2dautostart@autostart.service' 'app-unity\x2dindicator\x2dappearance@autostart.service'; do
  echo "$u $(systemctl --user show "$u" -p MainPID -p ActiveState -p NRestarts | tr '\n' ' ')"; done
echo "app units: $(systemctl --user list-units --all --no-legend --plain 'app-*@autostart.service' | awk '{print $1":"$3":"$4}' | md5sum | cut -c1-12)"
