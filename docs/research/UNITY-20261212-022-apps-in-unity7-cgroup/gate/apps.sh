#!/bin/bash
# apps.sh - UNITY-20261212-022 gate checks on target2 (as mike over ssh): opens xterm, nemo, mate-calc and LibreOffice
# Writer from the dash as a user does, before logout-u1.sh.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
for app in writer xterm mate-calc nemo; do xdotool key super; sleep 2; xdotool type --delay 80 "$app"; sleep 3; xdotool key Return; sleep 12; done
for a in soffice.bin xterm mate-calc nemo; do echo "$a: $(pgrep -u mike -x $a | head -1)"; done
systemctl --user list-units --no-legend 'app-gnome-*' | awk '{print $1}'
