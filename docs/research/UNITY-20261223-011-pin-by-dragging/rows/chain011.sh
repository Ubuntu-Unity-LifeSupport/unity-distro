#!/bin/bash
# chain011.sh - guest: reload (must be counted), then XTerm pinned from the Dash, which saves the list, counted, reload again
X=$(tr "\0" "\n" < /proc/$(pidof compiz)/environ | grep -E "^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)="); export $X LC_ALL=C
P=$(find /usr/lib/x86_64-linux-gnu/unity -name compiz-config-profile-setter); st() { journalctl -b --no-pager | grep -c "Starting plugin: unityshell"; }
re() { a=$(st); bash ~/rows/sess.sh $P $1 > /dev/null 2>&1; sleep 20; echo "$1: reloads $(($(st) - a))"; bash ~/rows/reloadpins.sh 0; }
bash ~/rows/reloadpins.sh 0; re unity; bash ~/rows/open.sh xterm > /dev/null; bash ~/rows/pdrag.sh r7 137 418 34 228 1 | head -1; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 1; echo "XTerm pinned:"; bash ~/rows/reloadpins.sh 0; re unity-lowgfx; re unity; bash ~/rows/place.sh show end
