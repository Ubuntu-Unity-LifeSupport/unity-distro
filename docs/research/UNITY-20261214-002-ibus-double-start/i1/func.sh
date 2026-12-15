#!/bin/bash
# func.sh STEP - UNITY-20261214-002 I1 functional checks on target2 (as mike over ssh; sudo where needed), DC
# conditions 4 and 7. The session must be at least 60 s old. Engine: ibus-m17n's m17n:ru:translit.
#   sources   input sources [xkb us, ibus m17n:ru:translit]; switch with gsettings (as the indicator does) and with
#             Super+Space; after each switch print `ibus engine`; then type "privet" into an xterm with the ibus source
#             active and print what arrived (Cyrillic expected), and once more with xkb us (Latin expected)
#   lock      with the ibus source active, lock the session (loginctl lock-session), type the password and Return at the
#             Unity lock screen, and report whether the session unlocked (org.gnome.ScreenSaver GetActive)
#   restart   kill ibus-daemon, start `ibus-daemon -drx` (as im-config would), switch the source with gsettings and
#             print `ibus engine` (u-s-d must have reconnected through IBusBus "connected"); journal lines of
#             unity-settings-daemon since the kill (CRITICAL, WARNING, ibus)
#   replace   DC condition 7: start `ibus-daemon --replace --panel disable --xim` against the running --daemonize one,
#             list both, then log out (Logout(1)) and after 20 s list ibus-daemon processes left in the old session's
#             scope and the old session's state
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|XMODIFIERS|GTK_IM_MODULE|QT_IM_MODULE)=')
K=org.gnome.desktop.input-sources
eng() { ibus engine 2>&1; }
typed() {  # $1 = label: type "privet" into a fresh xterm that writes the line to a file
  rm -f /tmp/t002-typed
  xterm -T t002typing -e sh -c 'read l; printf "%s" "$l" > /tmp/t002-typed' & x=$!
  sleep 3; w=$(xdotool search --name t002typing | head -1); xdotool windowactivate --sync "$w" 2>/dev/null; sleep 1
  xdotool type --delay 120 privet; sleep 1; xdotool key Return; sleep 2
  echo "   typed with $1: '$(cat /tmp/t002-typed 2>/dev/null)'"; kill $x 2>/dev/null
}
echo "== func $1 $(date -u +%FT%TZ) boot $(uptime -s); u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon); ibus-daemon $(pgrep -x ibus-daemon | tr '\n' ' ')"
case $1 in
sources)
  gsettings set $K sources "[('xkb', 'us'), ('ibus', 'm17n:ru:translit')]"; sleep 2
  gsettings set $K current 1; sleep 2; echo "   gsettings current=1: engine $(eng)"
  typed "ibus source (gsettings)"
  gsettings set $K current 0; sleep 2; echo "   gsettings current=0: engine $(eng)"
  typed "xkb us (gsettings)"
  xdotool key super+space; sleep 2; echo "   Super+Space: current=$(gsettings get $K current), engine $(eng)"
  typed "after Super+Space"
  xdotool key super+space; sleep 2; echo "   Super+Space again: current=$(gsettings get $K current), engine $(eng)"
  ;;
lock)
  gsettings set $K current 1; sleep 2; echo "   engine before lock: $(eng)"
  S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $1}')
  loginctl lock-session "$S"; sleep 5
  echo "   locked: ScreenSaver.GetActive $(gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive)"
  xdotool type --delay 150 2020; sleep 1; xdotool key Return; sleep 6
  echo "   after typing the password: ScreenSaver.GetActive $(gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive); engine $(eng)"
  ;;
restart)
  t0=$(date '+%F %T')
  for p in $(pgrep -u mike -x ibus-daemon); do kill "$p"; done; sleep 3
  echo "   after kill: ibus-daemon $(pgrep -x ibus-daemon || echo none)"
  gsettings set $K current 0; sleep 1
  ibus-daemon -drx; sleep 4
  echo "   started ibus-daemon -drx: $(pgrep -a -x ibus-daemon | tr '\n' ' ')"
  gsettings set $K current 1; sleep 2; echo "   gsettings current=1: engine $(eng)"
  gsettings set $K current 0; sleep 2; echo "   gsettings current=0: engine $(eng)"
  typed "after restart, xkb us"
  gsettings set $K current 1; sleep 2; typed "after restart, ibus source"
  journalctl --user -b --no-pager --since "$t0" | grep -i -E "unity-settings-daemon|keyboard-plugin" | grep -i -E "critical|warning|ibus" | sed 's/^/   journal: /' | head -20
  echo "   journal CRITICAL lines from u-s-d since kill: $(journalctl --user -b --no-pager --since "$t0" | grep -i unity-settings-daemon | grep -c CRITICAL)"
  ;;
replace)
  OLD=$(loginctl list-sessions --no-legend | awk '$4=="seat0" {print $1}')
  setsid ibus-daemon --replace --panel disable --xim > /dev/null 2>&1 < /dev/null & sleep 5
  for p in $(pgrep -x ibus-daemon); do echo "   running $p in $(sed -n 's|^0::||p' /proc/$p/cgroup): $(tr '\0' ' ' < /proc/$p/cmdline)"; done
  BUS=$DBUS_SESSION_BUS_ADDRESS
  sudo systemd-run --quiet --unit=t002-logout-replace --collect --uid=mike -E DBUS_SESSION_BUS_ADDRESS="$BUS" \
    gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 > /dev/null
  sleep 6
  loginctl show-session "$OLD" -p State --value 2>/dev/null | grep -q active && { xdotool key Return; echo "   end-session dialog confirmed"; }
  sleep 20
  echo "   old session $OLD after logout: state=$(loginctl show-session $OLD -p State --value 2>/dev/null || echo gone); left in its scope: $(cat /sys/fs/cgroup/user.slice/user-1000.slice/session-$OLD.scope/cgroup.procs 2>/dev/null | while read p; do echo -n "$p:$(cat /proc/$p/comm 2>/dev/null) "; done)"
  echo "   ibus-daemon now: $(pgrep -a -x ibus-daemon | tr '\n' ' ' || echo none)"
  ;;
esac
