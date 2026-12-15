#!/bin/bash
# srcmode.sh MODE TAG - UNITY-20261214-002, C's check for DC condition 5, on target2 (as mike over ssh, sudo): a user
# who switched im-config away from ibus (MODE = none or fcitx5) but kept an ibus engine in Unity's input sources
# ([xkb us, ibus m17n:ru:translit]). Sets the mode, starts a fresh session (`systemctl restart lightdm`), and when compiz
# is 60 s old records what the user gets:
#   - the session's GTK_IM_MODULE/XMODIFIERS, the running ibus-daemon/fcitx5 processes and their units, and the
#     ibus-daemon execs since the restart with their parent (exec trace);
#   - selecting the ibus source as the indicator does (gsettings current=1), then `ibus engine`, and typing "privet"
#     into a GTK entry (zenity --entry) and into an xterm (XIM): «привет» means the source works;
#   - the same after Super+Space twice (back to xkb, then to the ibus source again);
#   - a screenshot of the screen with the source selected (/var/tmp/t002s/srcmode-TAG.png: the panel's keyboard
#     indicator shows the current source);
#   - journal lines of unity-settings-daemon and indicator-keyboard since the restart that mention ibus or errors.
set -u
MODE=$1; TAG=$2; K=org.gnome.desktop.input-sources
im-config -n "$MODE" > /dev/null 2>&1
gsettings set $K sources "[('xkb', 'us'), ('ibus', 'm17n:ru:translit')]"; gsettings set $K current 0
F=$(ls -t /var/log/t002/execs-*.txt | head -1); n0=$(wc -l < "$F"); t0=$(date '+%F %T')
sudo systemctl restart lightdm; sleep 10
until cp=$(pgrep -u mike -x compiz | head -1) && [ -n "$cp" ] && [ "$(ps -o etimes= -p $cp)" -ge 60 ]; do sleep 5; done
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|XMODIFIERS|GTK_IM_MODULE|QT_IM_MODULE)=')
echo "== srcmode $TAG $(date -u +%FT%TZ): mode $MODE (~/.xinputrc: $(grep -v '^#' ~/.xinputrc | tr '\n' ' ')); u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon)"
echo "   session env: GTK_IM_MODULE=${GTK_IM_MODULE:-} XMODIFIERS=${XMODIFIERS:-}"
tail -n +$((n0 + 1)) "$F" | grep -E "argv: [^ ]*(ibus-daemon|fcitx5)( |$)" | sed 's/^/   exec: /'
for p in $(pgrep -x ibus-daemon) $(pgrep -x fcitx5); do echo "   running $p in $(sed -n 's|^0::||p' /proc/$p/cgroup): $(tr '\0' ' ' < /proc/$p/cmdline)"; done
typed_gtk() { rm -f /tmp/t002-gtk; (zenity --entry --title t002gtk > /tmp/t002-gtk 2>/dev/null &); sleep 3
  w=$(xdotool search --name t002gtk | head -1); xdotool windowactivate --sync "$w" 2>/dev/null; sleep 1
  xdotool type --delay 120 privet; sleep 1; xdotool key Return; sleep 2; echo "'$(cat /tmp/t002-gtk 2>/dev/null)'"; }
typed_x() { rm -f /tmp/t002-typed; xterm -T t002typing -e sh -c 'read l; printf "%s" "$l" > /tmp/t002-typed' & x=$!
  sleep 3; w=$(xdotool search --name t002typing | head -1); xdotool windowactivate --sync "$w" 2>/dev/null; sleep 1
  xdotool type --delay 120 privet; sleep 1; xdotool key Return; sleep 2; echo "'$(cat /tmp/t002-typed 2>/dev/null)'"; kill $x 2>/dev/null; }
gsettings set $K current 1; sleep 2
mkdir -p /var/tmp/t002s; gnome-screenshot -f /var/tmp/t002s/srcmode-$TAG.png 2>/dev/null
echo "   ibus source selected (gsettings current=1, as the indicator does): ibus engine: $(ibus engine 2>&1 | head -1)"
echo "   typed in GTK entry: $(typed_gtk); in xterm: $(typed_x)"
xdotool key super+space; sleep 2; echo "   Super+Space: current=$(gsettings get $K current), ibus engine: $(ibus engine 2>&1 | head -1)"
xdotool key super+space; sleep 2; echo "   Super+Space again: current=$(gsettings get $K current), ibus engine: $(ibus engine 2>&1 | head -1)"
echo "   typed in GTK entry: $(typed_gtk); in xterm: $(typed_x)"
journalctl --user -b --no-pager --since "$t0" | grep -E "unity-settings-daemon|indicator-keyboard" | grep -i -E "ibus|error|critical|warn" | sed 's/^/   journal: /' | head -12
gsettings set $K current 0
