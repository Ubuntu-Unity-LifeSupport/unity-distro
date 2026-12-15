#!/bin/bash
# logoutcycle.sh TAG - UNITY-20261214-002 on target2 (as mike over ssh, sudo): a user logout as in UNITY-20261212-020
# (org.gnome.SessionManager.Logout(1), the end-session dialog confirmed with Return), then 15 s later the processes left
# in the logged-out session's scope and its logind state, then the next session through `systemctl restart lightdm`.
# When the new compiz is 60 s old: every ibus-daemon exec and exit since the logout (trace/execs.bt), the running
# ibus-daemon processes with their units, and all logind sessions with their state.
set -u
TAG=$1
F=$(ls -t /var/log/t002/execs-*.txt | head -1); n0=$(wc -l < "$F")
cp=$(pgrep -u mike -x compiz | head -1)
ENV=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | tr '\n' ' ')
OLD=$(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $1}')
echo "== logoutcycle $TAG $(date -u +%FT%TZ) boot $(uptime -s); old session $OLD"
echo "   before: $(for p in $(pgrep -x ibus-daemon); do echo -n "$p[$(sed -n 's|^0::.*/||p' /proc/$p/cgroup)] "; done)"
BUS=$(tr '\0' '\n' < /proc/$cp/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
sudo systemd-run --quiet --unit=t002-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 > /dev/null
sleep 6
loginctl show-session $OLD -p State --value 2>/dev/null | grep -q active && { sudo -u mike env $ENV xdotool key Return; echo "   end-session dialog confirmed"; }
sleep 15
echo "   old session $OLD after 21 s: state=$(loginctl show-session $OLD -p State --value 2>/dev/null || echo gone); left in its scope: $(cat /sys/fs/cgroup/user.slice/user-1000.slice/session-$OLD.scope/cgroup.procs 2>/dev/null | while read p; do echo -n "$p:$(cat /proc/$p/comm 2>/dev/null) "; done)"
sudo systemctl restart lightdm
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
tail -n +$((n0 + 1)) "$F" | grep -E "argv: [^ ]*ibus-daemon" | sed 's/^/   /'
tail -n +$((n0 + 1)) "$F" | grep -E 'exit pid=([0-9]+) tid=\1 comm=ibus-daemon' | sed 's/^/   /'
for p in $(pgrep -x ibus-daemon); do
  echo "   running $p since $(LC_ALL=C ps -o lstart= -p $p | xargs) in $(sed -n 's|^0::||p' /proc/$p/cgroup): $(tr '\0' ' ' < /proc/$p/cmdline)"
done
loginctl list-sessions --no-legend | while read s rest; do echo "   session $s $(loginctl show-session $s -p Class -p Seat -p State | tr '\n' ' ')"; done
