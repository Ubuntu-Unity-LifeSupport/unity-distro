#!/bin/bash
# UNITY-20261212-012: logout of the seat0 Unity session, then a new autologin after D seconds, with no other session of
# mike (the ssh session that started this unit has closed). Runs as a system unit (root). Output: /root/r012-<tag>.txt
# usage: r012.sh TAG D [keep-other]  (keep-other: do not wait for the other sessions of mike to close)
TAG=$1; D=$2; KEEP=${3:-}; O=/root/r012-$TAG.txt
exec > $O 2>&1
export LC_ALL=C
ts() { date -u +%T.%N | cut -c1-12; }
sess() { loginctl list-sessions --no-legend | awk '$3=="mike"{print $1":"$4":"$6}' | tr '\n' ' '; }
mgr() { systemctl show user@1000.service -p MainPID -p ActiveState --value | tr '\n' ' '; }
echo "$(ts) start tag=$TAG D=$D keep-other=${KEEP:-no} unity-session $(dpkg-query -W -f '${Version}' unity-session)"
[ -z "$KEEP" ] && for i in $(seq 1 60); do n=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4!="seat0"' | grep -vc " manager"); [ "$n" = 0 ] && break; sleep 1; done
echo "$(ts) other mike sessions: $(loginctl list-sessions --no-legend | awk '$3=="mike"' | tr '\n' ';')"
echo "$(ts) user manager: $(mgr)"
echo "$(ts) SESSION_MANAGER in the user manager: $(sudo -u mike XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show-environment | grep ^SESSION_MANAGER)"
sudo -u mike DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 >/dev/null 2>&1
echo "$(ts) Logout(1) sent"
for i in $(seq 1 120); do s=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user"' | wc -l); [ "$s" = 0 ] && break; sleep 0.5; done
echo "$(ts) seat0 user session gone or 60 s passed; sessions: $(sess); user manager: $(mgr)"
echo "$(ts) SESSION_MANAGER in the user manager after the session: $(sudo -u mike XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show-environment 2>&1 | grep ^SESSION_MANAGER || echo none)"
for s in $(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user"{print $1}'); do
  echo "  session $s: $(loginctl show-session $s -p State -p Scope -p Leader | tr '\n' ' ')"
  sc=$(loginctl show-session $s -p Scope --value); systemctl status $sc --no-pager -n 0 2>/dev/null | sed -n '/CGroup/,$p' | head -15
done
sleep $D
echo "$(ts) after D=$D s: user manager: $(mgr)"
systemctl restart lightdm
echo "$(ts) lightdm restarted"
sleep 30
echo "$(ts) sessions: $(sess); user manager: $(mgr)"
echo "SESSION_MANAGER in the user manager: $(sudo -u mike XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show-environment | grep ^SESSION_MANAGER)"
echo "cinnamon-session ICE socket: $(ls -t /tmp/.ICE-unix/ | head -3 | tr '\n' ' ')"
sudo -u mike XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show app-pulseaudio@autostart.service -p ActiveState -p Result -p ExecMainStatus | tr '\n' ' '; echo
sudo -u mike XDG_RUNTIME_DIR=/run/user/1000 journalctl --user -u app-pulseaudio@autostart.service --since "-40s" -o cat --no-pager | tail -4
sudo -u mike XDG_RUNTIME_DIR=/run/user/1000 pactl list short modules | grep -E "x11-(xsmp|publish|cork)"
echo "$(ts) end"
