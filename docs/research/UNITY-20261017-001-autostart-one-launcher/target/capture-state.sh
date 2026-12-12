#!/bin/sh
# capture-state.sh - UNITY-20261017-001: record one package state on target (run as mike over ssh, session unlocked,
# about 3 min after a cold boot). Prints the sections the test plan compares between states.
export XDG_RUNTIME_DIR=/run/user/$(id -u)
export DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus
echo "== time"; date -u; uptime
echo "== kernel"; uname -r
echo "== versions"
dpkg-query -W -f '${Package} ${Version}\n' cinnamon-session unity-session unity-settings-daemon \
  libunity-settings-daemon1 unity-settings-daemon-schemas light-locker unity compiz-core lightdm xserver-xorg-core
echo "== session"; loginctl list-sessions --no-legend
for s in $(loginctl list-sessions --no-legend | awk '$3=="mike"{print $1}'); do
  loginctl show-session "$s" -p Seat -p Type -p State -p LockedHint -p Active; done
echo "== debug drop-ins (must be none)"
systemctl --user cat unity-session.service | grep -E '^# ' ; ls ~/.config/systemd/user/unity-session.service.d 2>/dev/null
echo "== unity-settings-daemon"
systemctl --user show unity-settings-daemon.service -p ActiveState -p SubState -p MainPID -p NRestarts
for p in $(pgrep -x unity-settings-); do
  echo "$p ppid=$(ps -o ppid= -p $p | tr -d ' ') parent=$(ps -o comm= -p $(ps -o ppid= -p $p)) cgroup=$(cut -d/ -f2- /proc/$p/cgroup | awk -F/ '{print $NF}') cmd=$(tr '\0' ' ' </proc/$p/cmdline)"; done
echo "== light-locker"
for p in $(pgrep -x light-locker); do
  echo "$p parent=$(ps -o comm= -p $(ps -o ppid= -p $p)) cgroup=$(awk -F/ '{print $NF}' /proc/$p/cgroup)"; done
echo "== failed user units"; systemctl --user --failed --no-legend --plain
echo "== app units with restarts"
systemctl --user list-units --all --no-legend --plain 'app-*@autostart.service' | awk '{print $1}' | while read -r u; do
  n=$(systemctl --user show "$u" -p NRestarts --value); [ "$n" != 0 ] && echo "$u NRestarts=$n"; done; echo "(end)"
echo "== GetClients"
for c in $(dbus-send --session --print-reply --dest=org.gnome.SessionManager /org/gnome/SessionManager \
    org.gnome.SessionManager.GetClients | awk -F'"' '/object path/{print $2}'); do
  id=$(dbus-send --session --print-reply --dest=org.gnome.SessionManager "$c" org.gnome.SessionManager.Client.GetAppId 2>/dev/null | awk -F'"' '/string/{print $2}')
  pid=$(dbus-send --session --print-reply --dest=org.gnome.SessionManager "$c" org.gnome.SessionManager.Client.GetUnixProcessId 2>/dev/null | awk '/uint32/{print $2}')
  echo "app=$id pid=$pid comm=$( [ -n "$pid" ] && [ "$pid" != 0 ] && ps -o comm= -p "$pid")"; done
echo "== cinnamon-session journal: warnings"
journalctl --user -b --no-pager -o short-monotonic -t cinnamon-session-binary -t cinnamon-session -p warning | tail -40
journalctl -b --no-pager -o short-monotonic | grep -iE 'cinnamon-session.*(required|failed to register|unity-settings)' | tail -20
echo "== inventory"; python3 ~/inventory.py
