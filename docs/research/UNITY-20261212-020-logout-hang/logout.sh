#!/bin/bash
# logout.sh TAG - UNITY-20261212-020 on target2, run with sudo over a short ssh call that exits at once. Starts
# capture.sh in its own root transient unit, then sends Logout(1) (no dialog) to the graphical session's session
# manager from another root transient unit running gdbus as mike with that session's bus address. Nothing here runs in
# mike's login session, so the user manager is not kept alive by this script.
set -u
TAG=$1
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" {print $1}' | head -1)
[ -n "$S" ] || { echo "no seat0 session of mike"; exit 1; }
SCOPE=session-$S.scope
P=$(cat /sys/fs/cgroup/user.slice/user-1000.slice/$SCOPE/cgroup.procs | while read p; do [ "$(cat /proc/$p/comm)" = cinnamon-sessio ] && echo $p; done | head -1)
[ -n "$P" ] || P=$(pgrep -u mike -x compiz | head -1)
BUS=$(tr '\0' '\n' < /proc/$P/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
mkdir -p /var/log/t020
echo "== logout $TAG $(date -u +%FT%TZ) session $S ($SCOPE) uptime $(cut -d' ' -f1 /proc/uptime) session-age $(ps -o etimes= -p $P | tr -d ' ') s" | tee -a /var/log/t020/summary.txt
systemd-run --quiet --unit=t020-cap-$TAG --collect /bin/bash /home/mike/p1/capture.sh "$TAG" "$SCOPE"
sleep 1
systemd-run --quiet --unit=t020-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager \
  --method org.gnome.SessionManager.Logout 1
echo "   Logout(1) sent at uptime $(cut -d' ' -f1 /proc/uptime)" | tee -a /var/log/t020/summary.txt
