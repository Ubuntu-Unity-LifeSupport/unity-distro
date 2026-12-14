#!/bin/bash
# scopetest.sh TAG - UNITY-20261214-008 on target2, run with sudo: does an app-gnome-*.scope (what U1 will create for
# every launch) stop with the graphical session? Starts `sleep 600` in app-gnome-t008test-TAG.scope through
# systemd-run --user --scope as mike in the seat0 session's environment, prints the scope's PartOf, TimeoutStopUSec
# and DropInPaths, sends Logout(1) to the session manager, waits 25 s, and reports whether the scope and its sleep are
# still there. The user manager stays alive through this ssh connection, like a user manager reused by the next login.
set -u
TAG=$1
cp=$(pgrep -u mike -x compiz | head -1)
ENV=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | tr '\n' ' ')
U=app-gnome-t008test-$TAG.scope
sudo -u mike env $ENV setsid systemd-run --user --scope --quiet --unit=$U --collect sleep 600 > /dev/null 2>&1 &
sleep 3
sp=$(pgrep -u mike -n -x sleep)
echo "== scopetest $TAG $(date -u +%FT%TZ) boot $(uptime -s): $U sleep $sp; $(systemctl --user -M mike@ show -p ActiveState -p PartOf -p TimeoutStopUSec -p DropInPaths $U | xargs)"
P=$(pgrep -u mike -x cinnamon-sessio | head -1); [ -n "$P" ] || P=$cp
BUS=$(tr '\0' '\n' < /proc/$P/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
tl=$(cut -d' ' -f1 /proc/uptime)
systemd-run --quiet --unit=t008-scope-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
sleep 25
echo "   after Logout(1) at uptime $tl: seat0 sessions $(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $3}' | tr '\n' ' '); graphical-session.target $(systemctl --user -M mike@ is-active graphical-session.target); $U $(systemctl --user -M mike@ is-active $U); sleep $sp alive: $(kill -0 $sp 2>/dev/null && echo yes || echo no)"
journalctl -b --no-pager -o short-monotonic | awk -v a="$tl" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a && t <= a+30) print}}' | grep -E "t008test|Stopped target graphical-session.target" | sed 's/^/   /'
