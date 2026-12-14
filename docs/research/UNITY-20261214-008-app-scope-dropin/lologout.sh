#!/bin/bash
# lologout.sh MODE TAG - UNITY-20261214-008 on target2, run with sudo: LibreOffice Writer with unsaved text at logout.
#   MODE unity7  Writer launched from the dash, as today (it runs in unity7.service)
#   MODE scope   Writer started by systemd-run --user --scope in app-gnome-libreoffice-writer-TAG.scope, the way U1
#                will place it (the drop-in under test must be in /etc/systemd/user/app-gnome-.scope.d/)
# Closes the tip-of-the-day dialog, types a line of text into the new document (unsaved), sends Logout(1) to the session manager the way logout.sh of
# UNITY-20261212-020 does; if the end-session dialog appears (unsaved work), confirms it with Return as a user would;
# waits 40 s in all, then reports from the journal: the stop of the unit or scope holding Writer,
# any stop-sigterm timeout, when soffice.bin ended and how (exit or signal), and whether LibreOffice wrote recovery
# data (files changed in its backup directory).
set -u
MODE=$1; TAG=$2
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" {print $1}' | head -1)
cp=$(pgrep -u mike -x compiz | head -1)
ENV=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | tr '\n' ' ')
asmike() { sudo -u mike env $ENV "$@"; }
B=/home/mike/.config/libreoffice/4/user/backup
mkdir -p /var/log/t008
before=$(find $B -type f -printf '%p %T@\n' 2>/dev/null | sort)
t0=$(cut -d' ' -f1 /proc/uptime)
echo "== lologout $MODE $TAG $(date -u +%FT%TZ) session $S uptime $t0; drop-ins: $(ls /etc/systemd/user/app-gnome-.scope.d/ 2>/dev/null | tr '\n' ' ')$(cat /etc/systemd/user/app-gnome-.scope.d/*.conf 2>/dev/null | grep -E '^[A-Z]' | tr '\n' ' ')"
if [ "$MODE" = unity7 ]; then
  asmike xdotool key super; sleep 2; asmike xdotool type --delay 80 writer; sleep 3; asmike xdotool key Return
else
  U="app-gnome-libreoffice\\x2dwriter-$TAG.scope"
  asmike setsid systemd-run --user --scope --quiet --unit="$U" --collect libreoffice --writer > /dev/null 2>&1 &
fi
for i in $(seq 60); do w=$(asmike xdotool search --onlyvisible --class libreoffice 2>/dev/null | tail -1); [ -n "$w" ] && break; sleep 1; done
sleep 8
asmike xdotool key Escape; sleep 2
w=$(asmike xdotool search --onlyvisible --name "LibreOffice Writer" | tail -1)
asmike xdotool windowactivate --sync "$w"; sleep 1; asmike xdotool type --delay 50 "unsaved text $TAG"; sleep 2
sb=$(pgrep -u mike -x soffice.bin | head -1)
echo "   soffice.bin $sb cgroup $(sed 's|^0::/user.slice/user-1000.slice/user@1000.service/||' /proc/$sb/cgroup); window '$(asmike xdotool getwindowname "$w")'"
P=$(pgrep -u mike -x cinnamon-sessio | head -1); [ -n "$P" ] || P=$cp
BUS=$(tr '\0' '\n' < /proc/$P/environ | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
tl=$(cut -d' ' -f1 /proc/uptime)
systemd-run --quiet --unit=t008-logout-$TAG --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
echo "   Logout(1) at uptime $tl"
sleep 6
if loginctl list-sessions --no-legend | awk '$4=="seat0"' | grep -q mike; then tc=$(cut -d' ' -f1 /proc/uptime); asmike xdotool key Return; echo "   end-session dialog shown (unsaved work); confirmed with Return at uptime $tc"; fi
sleep 34
J=$( { journalctl -b --no-pager -o short-monotonic; journalctl -b --no-pager -o short-monotonic _UID=1000; } | sort -u | awk -v a="$tl" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a && t <= a+45) print}}')
echo "$J" > /var/log/t008/journal-$TAG.txt
echo "$J" | grep -E "app-gnome-libreoffice|Stopped unity7|unity7.service: Consumed|Stopped target graphical-session.target|stop-sigterm|soffice|Removed session $S|Stopping app-gnome|Stopped app-gnome|app-gnome-libreoffice.*(Consumed|Killing|Deactivated)" | grep -v -E "compiz\[|apparmor=" | sed 's/^/   /' | head -20
echo "   soffice.bin $sb still alive: $(kill -0 $sb 2>/dev/null && echo yes || echo no); seat0 sessions now: $(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $3}' | tr '\n' ' ')"
after=$(find $B -type f -printf '%p %T@\n' 2>/dev/null | sort)
echo "   recovery files changed: $(comm -13 <(echo "$before") <(echo "$after") | wc -l) ($(comm -13 <(echo "$before") <(echo "$after") | awk '{print $1}' | xargs -r -n1 basename | tr '\n' ' '))"
