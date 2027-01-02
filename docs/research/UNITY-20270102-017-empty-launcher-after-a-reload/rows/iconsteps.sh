#!/bin/bash
# iconsteps.sh STEP... - guest: one step, then the shell is loaded again (unity-lowgfx, then unity), pinned icons at their places counted before and after, each time. Steps: nothing dash desk deskout trash scale list
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }; cd ~/rows; S=com.canonical.Unity.Launcher; F="$(gsettings get $S favorites)"; mkdir -p log/is
echo "$(date -u +%FT%TZ) unity $(dpkg-query -W -f '${Version}' unity | sed 's/.*+//') shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), nux $(dpkg-query -W -f '${Version}' libnux-4.0-0 | sed 's/.*+//'), compiz $(pidof compiz) for $(ps -o etimes= -p $(pidof compiz) | tr -d ' ') s"
for s in "$@"; do case $s in
  nothing) ;;
  dash) bash open.sh xterm > /dev/null 9>&-; bash pdrag.sh is1 137 418 34 228 1 | head -1; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 1;;
  desk) bash pdrag.sh is2 152 195 34 228 1 | head -1;;
  deskout) xdotool mousemove 152 195; sleep 0.4; xdotool mousedown 1; sleep 0.3; for i in $(seq 1 25); do xdotool mousemove $((152 - 118 * i / 25)) $((195 + 33 * i / 25)); sleep 0.03; done; for i in 1 2 3 4 5; do xdotool mousemove 34 $((228 + i % 2)); sleep 0.2; done
    for i in $(seq 1 25); do xdotool mousemove $((34 + 118 * i / 25)) $((228 - 33 * i / 25)); sleep 0.03; done; sleep 0.3; xdotool mouseup 1; sleep 2; echo "over the launcher and back to its own place; files: $(ls ~/Рабочий\ стол | wc -l)";;
  trash) bash open.sh xterm > /dev/null 9>&-; bash pdrag.sh is3 137 418 32 767 1 | head -1; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 1;;
  scale) O=$(xrandr | awk '/ connected/{print $1; exit}'); gsettings set com.ubuntu.user-interface scale-factor "{'$O': 16}"; sleep 6; gsettings reset com.ubuntu.user-interface scale-factor; sleep 6;;
  list) gsettings set $S favorites "$(echo "$F" | sed "s#^\[#['application:///home/mike/Рабочий стол/marked.desktop', #")"; sleep 2;;
 esac; echo "--- step $s"; bash reloadpins.sh 2 2>/dev/null; cp log/more/reload-2.png log/is/$s.png; done
gsettings set $S favorites "$F"; echo "compiz $(pidof compiz); setting $([ "$(gsettings get $S favorites)" = "$F" ] && echo "as before" || echo CHANGED)"; echo STEPS-END
