#!/bin/bash
# standing.sh - guest: a marked desktop file is held over the launcher; the shell is loaded again; 20 s later the button is let go. Stops as void if no reload is counted
X=$(tr "\0" "\n" < /proc/$(pidof compiz)/environ | grep -E "^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)="); export $X LC_ALL=C; mkdir -p ~/rows/log/more
P=$(find /usr/lib/x86_64-linux-gnu/unity -name compiz-config-profile-setter); cnt() { journalctl -b --no-pager | grep -c "Starting plugin: unityshell"; }
S=com.canonical.Unity.Launcher; f0="$(gsettings get $S favorites)"; c0=$(pidof compiz)
xdotool mousemove 152 195; sleep 0.5; xdotool mousedown 1; sleep 0.3
for i in $(seq 1 25); do xdotool mousemove $((152 - 120 * i / 25)) $((195 + 33 * i / 25)); sleep 0.03; done; for i in 1 2 3 4; do xdotool mousemove 32 $((228 + i % 2)); sleep 0.15; done
gnome-screenshot -f ~/rows/log/more/standing-1.png 2>/dev/null; a=$(cnt); q=unity-lowgfx; [ "${1:-low}" = back ] && q=unity; bash ~/rows/sess.sh $P $q > /dev/null 2>&1; sleep 20; n=$(($(cnt) - a)); gnome-screenshot -f ~/rows/log/more/standing-2.png 2>/dev/null
xdotool mousemove 700 500; sleep 0.3; xdotool mouseup 1; sleep 1; xdotool click 1; sleep 1
[ $n -gt 0 ] && echo "reloads while held ($q): $n, compiz $(pidof compiz), was $c0; list $([ "$(gsettings get $S favorites)" = "$f0" ] && echo unchanged || echo CHANGED)" || echo "VOID: no reload while held"
