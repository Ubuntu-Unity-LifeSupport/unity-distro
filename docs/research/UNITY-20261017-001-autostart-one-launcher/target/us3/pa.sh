#!/bin/sh
# pulseaudio's X11 modules and the units that could load them
export LANG=C XDG_RUNTIME_DIR=/run/user/$(id -u)
date -u; dpkg-query -W -f '${Package} ${Version}\n' unity-session cinnamon-session pulseaudio
echo "SESSION_MANAGER in the user manager: $(systemctl --user show-environment | grep -c '^SESSION_MANAGER=')"
for u in 'app-pulseaudio@autostart.service' pulseaudio-x11.service pulseaudio.service; do
  echo "$u: $(systemctl --user show "$u" -p ActiveState -p Result -p ExecMainStartTimestampMonotonic -p ExecMainStatus | tr '\n' ' ')"; done
echo "== journal app-pulseaudio@autostart (this boot)"; journalctl --user -b --no-pager -o short-monotonic -u 'app-pulseaudio@autostart.service' | tail -8
echo "== journal pulseaudio-x11.service (this boot)"; journalctl --user -b --no-pager -o short-monotonic -u pulseaudio-x11.service | tail -3
echo "== start-pulseaudio-x11 processes started by cinnamon-session (this boot)"; journalctl -b --no-pager -o short-monotonic | grep -c 'start-pulseaudio-x11'
echo "== modules"; pactl list modules short | grep -i x11
