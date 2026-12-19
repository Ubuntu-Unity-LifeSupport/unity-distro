#!/bin/bash
# envq.sh LABEL - UNITY-20261215-007 on target2 (as mike over ssh): where the input-method variables stand now.
#   - the im-config mode (~/.xinputrc, im-config -m);
#   - the user manager: its start time and PID (user@1000.service), and GTK_IM_MODULE, QT_IM_MODULE, XMODIFIERS,
#     CLUTTER_IM_MODULE, SDL_IM_MODULE, GLFW_IM_MODULE and INPUT_METHOD in `systemctl --user show-environment`;
#   - the dbus-daemon's activation environment is not readable directly; it follows the same imports;
#   - the same variables in the environment of compiz (started by unity7.service), unity-settings-daemon and the
#     Xsession process (the session leader that ran /etc/X11/Xsession.d), when they run;
#   - which input-method daemons run (ibus-daemon, fcitx5).
# Also: DISPLAY/XAUTHORITY in the manager against the session, and the IM variables of a gnome-screenshot service
# D-Bus-activated by dbus-daemon itself (no SystemdService=), started for the probe and ended after it.
set -u
export DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-unix:path=/run/user/1000/bus}
V='GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS|CLUTTER_IM_MODULE|SDL_IM_MODULE|GLFW_IM_MODULE|INPUT_METHOD'
pick() { tr '\0' '\n' 2>/dev/null | grep -E "^($V)=" | sort | tr '\n' ' '; }
echo "== envq ${1:-} $(date -u +%FT%TZ) boot $(uptime -s)"
echo "  im-config: ~/.xinputrc $(grep -v '^#' ~/.xinputrc 2>/dev/null | tr '\n' ' ' || true); -m: $(im-config -m 2>/dev/null | tr '\n' '|')"
mp=$(systemctl show user@1000.service -p MainPID --value)
echo "  user manager pid $mp, since $(systemctl show user@1000.service -p ActiveEnterTimestamp --value)"
echo "  manager env: $(systemctl --user show-environment 2>/dev/null | grep -E "^($V)=" | sort | tr '\n' ' ')"
for n in compiz unity-settings- Xsession run-systemd-ses; do
  for p in $(pgrep -u mike -x "$n" | head -1); do echo "  $n ($p): $(pick < /proc/$p/environ)"; done
done
x=$(pgrep -u mike -f -x '/bin/sh /etc/X11/Xsession .*' | head -1); [ -n "$x" ] && echo "  Xsession sh ($x): $(pick < /proc/$x/environ)"
echo "  IM daemons: ibus-daemon $(pgrep -u mike -x ibus-daemon | tr '\n' ' ')fcitx5 $(pgrep -u mike -x fcitx5 | tr '\n' ' ')"
echo "  manager DISPLAY: $(systemctl --user show-environment | grep -E '^(DISPLAY|XAUTHORITY)=' | tr '\n' ' '); session DISPLAY: $(tr '\0' '\n' < /proc/$(pgrep -u mike -x compiz | head -1)/environ 2>/dev/null | grep ^DISPLAY=)"
pkill -u mike -x gnome-screensho 2>/dev/null; sleep 0.5
gdbus call --session --dest org.gnome.Screenshot --object-path /org/gnome/Screenshot --method org.freedesktop.DBus.Peer.Ping >/dev/null 2>&1; sleep 2
for p in $(pgrep -u mike -x gnome-screensho | head -1); do echo "  D-Bus-activated gnome-screenshot ($p): $(tr '\0' '\n' < /proc/$p/environ | grep -E "^($V)=" | sort | sed 's/=$/=<empty>/' | tr '\n' ' ')"; done
pkill -u mike -x gnome-screensho 2>/dev/null
echo "  sessions: $(loginctl list-sessions --no-legend | awk '$3=="mike"{print $1":"$4":"$6}' | tr '\n' ' ')"
