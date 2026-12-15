#!/bin/bash
# snaplogout.sh TAG - UNITY-20261214-008 on target2, run with sudo: a snap application (Firefox) started through
# systemd-run --user --scope in app-gnome-firefox-TAG.scope, then a logout (DC condition 6, the logout part; U1's real
# placement of a snap launch is tested in UNITY-20261212-022). Records which units the Firefox processes are in
# (snap run moves itself into its own snap.firefox.*.scope), sends Logout(1), confirms the end-session dialog if one
# appears, and after 30 s reports which of those units and processes are left.
set -u
TAG=$1
cp=$(pgrep -u mike -x compiz | head -1)
ENV=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | tr '\n' ' ')
asmike() { sudo -u mike env $ENV "$@"; }
U="app-gnome-firefox-$TAG.scope"
echo "== snaplogout $TAG $(date -u +%FT%TZ) boot $(uptime -s); drop-ins for app-gnome: $(ls /usr/lib/systemd/user/app-gnome-.scope.d/ /etc/systemd/user/app-gnome-.scope.d/ 2>/dev/null | tr '\n' ' ')"
asmike setsid systemd-run --user --scope --quiet --unit="$U" --collect firefox > /dev/null 2>&1 &
sleep 25
P=$(pgrep -u mike -f '^/snap/firefox/[0-9]+/usr/lib/firefox/firefox' | tr '\n' ' ')
echo "   firefox processes: $(echo $P | wc -w); their units:"
for p in $P; do sed 's|^0::/user.slice/user-1000.slice/user@1000.service/||' /proc/$p/cgroup; done | sort | uniq -c | sed 's/^/     /'
echo "   $U: $(systemctl --user -M mike@ is-active $U 2>&1); snap scopes: $(systemctl --user -M mike@ list-units --no-legend 'snap.firefox*' | awk '{print $1, $3, $4}' | tr '\n' ';')"
for u in $(systemctl --user -M mike@ list-units --no-legend 'snap.firefox*' | awk '{print $1}'); do echo "   $u: $(systemctl --user -M mike@ show -p PartOf -p DropInPaths $u | xargs)"; done
S=$(pgrep -u mike -x cinnamon-sessio | head -1); [ -n "$S" ] || S=$cp
BUS=$(tr '\0' '\n' < /proc/$S/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
tl=$(cut -d' ' -f1 /proc/uptime)
systemd-run --quiet --unit=t008-snap-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
echo "   Logout(1) at uptime $tl"
sleep 6
if loginctl list-sessions --no-legend | awk '$4=="seat0"' | grep -q mike; then asmike xdotool key Return; echo "   end-session dialog confirmed with Return"; fi
sleep 24
L=$(for p in $P; do kill -0 $p 2>/dev/null && echo $p; done | wc -l)
echo "   after logout: seat0 $(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $3}' | tr '\n' ' '); firefox processes left: $L of $(echo $P | wc -w); $U $(systemctl --user -M mike@ is-active $U 2>&1); snap scopes: $(systemctl --user -M mike@ list-units --no-legend 'snap.firefox*' | awk '{print $1, $3, $4}' | tr '\n' ';')"
journalctl -b --no-pager -o short-monotonic _UID=1000 | awk -v a="$tl" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a && t <= a+31) print}}' | grep -E "firefox|Stopped target graphical-session.target" | grep -E "Stopping|Stopped|timed out|Consumed" | sed 's/^/   /' | head -12
