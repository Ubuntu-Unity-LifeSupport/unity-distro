#!/bin/bash
# env.sh - UNITY-20261214-003 on target2 (as mike over ssh), in a Unity session at least 60 s old: where XDG_SEAT_PATH
# (and XDG_SEAT, XDG_SESSION_ID, which indicator-session's users and guest code read too) is present. Prints, for each
# process: the session processes (lightdm's session child, compiz, light-locker), the user manager's environment and
# the indicator-session-service and unity-panel-service processes; then the panel units, the lockscreen units and who
# imports the environment into the user manager.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
echo "== env $(date -u +%FT%TZ) boot $(uptime -s); indicator-session $(dpkg-query -W -f='${Version}' indicator-session)"
show() { # pid label
  local v; v=$(sudo tr '\0' '\n' < /proc/$1/environ 2>/dev/null | grep -E '^XDG_(SEAT|SEAT_PATH|SESSION_ID|SESSION_PATH|SESSION_TYPE|CURRENT_DESKTOP)=' | tr '\n' ' ')
  echo "  $2 pid $1 ($(ps -o comm= -p $1)): ${v:-none}"
}
for c in lightdm-session gnome-session-binary cinnamon-session unity-session compiz light-locker indicator-session-service unity-panel-service; do
  for p in $(pgrep -u mike -x "$c"); do show $p "$c [$(ps -o args= -p $p | cut -c1-60)]"; done
done
echo "  user manager: $(systemctl --user show-environment | grep -E '^XDG_(SEAT|SEAT_PATH|SESSION_ID|SESSION_PATH)=' | tr '\n' ' ')"
echo "  loginctl: $(loginctl list-sessions --no-legend | tr -s ' ' | tr '\n' ';')"
systemctl --user list-units --all --plain --no-legend 'indicator-session*' 'unity-panel-service*' 'light-locker*' 'unity-lock*' | sed 's/^/  unit: /'
systemctl --user cat indicator-session.service 2>/dev/null | grep -vE '^\s*$' | sed 's/^/  | /'
