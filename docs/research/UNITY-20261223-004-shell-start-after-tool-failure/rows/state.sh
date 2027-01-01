#!/bin/bash
# state.sh USER NAME - guest: what this login gave: shell there, restarts, profile, lines of the selector
U=$1; I=$(id -u $U); r() { echo 2020 | sudo -S -p "" -u $U env XDG_RUNTIME_DIR=/run/user/$I DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$I/bus "$@"; }
P=$(pgrep -u $U -x compiz | head -1); echo "== $2 user $U $(date -u +%T) up $(cut -d. -f1 /proc/uptime) s, compiz ${P:-NONE}, panel $(pgrep -u $U -f '[u]nity-panel-service' | wc -l)"
r systemctl --user show unity7.service -p ActiveState -p SubState -p NRestarts -p ExecMainStatus | tr '\n' ' '; r systemctl --user is-active unity-session.target
echo "Unity answers: $(r timeout 5 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>&1 | cut -c1-90)"
[ -n "$P" ] && { E=$(echo 2020 | sudo -S -p "" cat /proc/$P/environ | tr '\0' '\n' | grep -E '^(DISPLAY|XAUTHORITY|COMPIZ_CONFIG_PROFILE)='); echo "mark: $(r env $(echo "$E") xprop -root _NET_SUPPORTED | grep -c _UNITY_SHELL); $(echo "$E" | grep COMPIZ)"; }
echo "profile key $(r gsettings get org.compiz current-profile), wanted low graphics $(r gsettings get com.canonical.Unity lowgfx), file: $(echo 2020 | sudo -S -p "" cat $(getent passwd $U | cut -d: -f6)/.config/compiz-1/compizconfig/config 2>/dev/null | tr '\n' ' ')"
for t in setter check; do echo "$t started: $(echo 2020 | sudo -S -p "" cat /run/user/$I/rows-$t 2>/dev/null | wc -l)"; done
echo 2020 | sudo -S -p "" journalctl -b --no-pager -o cat _UID=$I | grep -E "failed \([0-9]+\)|(Main process|Control process) exited|Failed with result|start request repeated" | sort | uniq -c | cut -c1-150
