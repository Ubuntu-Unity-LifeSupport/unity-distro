#!/bin/bash
# logout-u1.sh TAG - UNITY-20261212-022 U1 test on target2, run with sudo: logout with applications in U1's
# app-gnome scopes. Types unsaved text into the open LibreOffice Writer window, lists the app-gnome scopes and their
# PartOf/stop timeout, sends Logout(1) to the session manager (as UNITY-20261212-020's logout.sh), confirms the
# end-session dialog with Return as a user would, and after 30 s reports how each app-gnome scope stopped (journal),
# any stop timeout, and which application processes are left.
set -u
TAG=$1
cp=$(pgrep -u mike -x compiz | head -1)
ENV=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | tr '\n' ' ')
asmike() { sudo -u mike env $ENV "$@"; }
w=$(asmike xdotool search --onlyvisible --name "LibreOffice Writer" | tail -1)
[ -n "$w" ] && { asmike xdotool windowactivate --sync "$w"; sleep 1; asmike xdotool type --delay 50 "unsaved $TAG"; sleep 2; }
echo "== logout-u1 $TAG $(date -u +%FT%TZ) boot $(uptime -s); unity $(dpkg-query -W -f='${Version}' unity)"
for u in $(systemctl --user -M mike@ list-units --no-legend 'app-gnome-*' | awk '{print $1}'); do
  echo "   $u: $(systemctl --user -M mike@ show -p PartOf -p TimeoutStopUSec -p DropInPaths $u | xargs)"
done
P=$(pgrep -u mike -x soffice.bin; pgrep -u mike -x nemo; pgrep -u mike -x xterm; pgrep -u mike -x mate-calc)
S=$(pgrep -u mike -x cinnamon-sessio | head -1); [ -n "$S" ] || S=$cp
BUS=$(tr '\0' '\n' < /proc/$S/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
tl=$(cut -d' ' -f1 /proc/uptime)
systemd-run --quiet --unit=t022-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
echo "   Logout(1) at uptime $tl"
sleep 6
if loginctl list-sessions --no-legend | awk '$4=="seat0"' | grep -q mike; then asmike xdotool key Return; echo "   end-session dialog confirmed with Return"; fi
sleep 24
journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$tl" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a && t <= a+31) print}}' | grep -E "app-gnome|Stopped unity7|Stopped target graphical-session.target|stop-sigterm" | grep -E "Stopping|Stopped|timed out|Killing" | sed 's/^/   /'
echo "   left: $(for p in $P; do kill -0 $p 2>/dev/null && ps -o comm= -p $p; done | tr '\n' ' '); app-gnome units: $(systemctl --user -M mike@ list-units --no-legend 'app-gnome-*' | wc -l); seat0: $(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $3}' | tr '\n' ' ')"
