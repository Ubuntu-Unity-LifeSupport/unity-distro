#!/bin/bash
# volkey.sh - UNITY-20261214-004 on target2 (as mike over ssh): the real volume-key path (unity-settings-daemon's
# media keys -> notify-osd's synchronous volume bubble). Starts notify-osd in the session locale if it is not running
# (the package has no D-Bus activation file), then presses XF86AudioRaiseVolume once unlocked and once while Unity's
# lock is up, recording the Notify calls (with their synchronous hint) and NotificationClosed on the session bus, and
# notify-osd's bubble windows. Screenshots in /var/tmp/.t004/vol-*.png.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|LANG)=')
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
pgrep -u mike -x notify-osd >/dev/null || { setsid /usr/libexec/notify-osd > /tmp/nosd.log 2>&1 < /dev/null & sleep 2; }
echo "== volkey $(date -u +%FT%TZ); notify-osd $(dpkg-query -W -f='${Version}' notify-osd) pid $(pgrep -u mike -x notify-osd); LANG=$LANG; light-locker $(pgrep -u mike -x light-locker || echo none); u-s-d $(pgrep -u mike -x unity-settings- || echo none)"
dbus-monitor --session "interface='org.freedesktop.Notifications'" > /tmp/vol-dbus.txt 2>&1 & M=$!; sleep 0.5
xdotool key XF86AudioRaiseVolume; sleep 1; gnome-screenshot -f /var/tmp/.t004/vol-unlocked.png 2>/dev/null
echo "  unlocked key press done $(date -u +%T)"
sleep 4
loginctl lock-session $S; sleep 4
echo "  locked: LockedHint $(loginctl show-session $S -p LockedHint --value)"
xdotool key XF86AudioRaiseVolume; sleep 1
echo "  locked key press done $(date -u +%T)"
sleep 2; loginctl unlock-session $S; sleep 1.5; gnome-screenshot -f /var/tmp/.t004/vol-after-unlock.png 2>/dev/null
sleep 4; kill $M
echo "  Notify calls: $(grep -c 'member=Notify$' /tmp/vol-dbus.txt), with synchronous hint: $(grep -c 'x-canonical-private-synchronous' /tmp/vol-dbus.txt), NotificationClosed: $(grep -c 'member=NotificationClosed' /tmp/vol-dbus.txt)"
grep -A1 'x-canonical-private-synchronous' /tmp/vol-dbus.txt | grep -oE 'string "[a-z-]+"' | sort | uniq -c | sed 's/^/  sync hint value: /'
