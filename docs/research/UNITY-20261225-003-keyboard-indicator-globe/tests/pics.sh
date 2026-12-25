#!/bin/bash
# pics.sh TAG - test machine, as mike, session open and unlocked (UNITY-20261225-003): pictures of the panel and of the
# keyboard indicator's open menu with three layouts (us, ru, gb), under the default dark theme and under the light
# one (GTK theme Yaru, icon theme Yaru-purple). The menu is opened with real key events from a uinput keyboard
# (keyd.py): Alt+F10, then Right three times. Restores sources and themes.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority
S=org.gnome.desktop.input-sources; I=org.gnome.desktop.interface; K=$(gsettings get $S sources); cd /home/mike/p3
echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-keyboard) pid $(pidof indicator-keyboard-service); unity $(dpkg-query -W -f '${Version}' unity)"
gsettings set $S sources "[('xkb', 'us'), ('xkb', 'ru'), ('xkb', 'gb')]"; sleep 2
shots() {  # $1 = name of the theme state
  for c in 0 1 2; do gsettings set $S current $c; sleep 1.5; gnome-screenshot -f $TAG-$1-panel-$c.png 2>/dev/null; done
  gsettings set $S current 1; sleep 1
  python3 kb.py key alt+f10 sleep:1.0 right sleep:0.6 right sleep:0.6 right sleep:1.2; gnome-screenshot -f $TAG-$1-menu.png 2>/dev/null
  python3 kb.py key esc sleep:0.5 esc sleep:0.5; }
TAG=$1; shots dark
gsettings set $I gtk-theme Yaru; gsettings set $I icon-theme Yaru-purple; sleep 4; shots light
gsettings reset $I gtk-theme; gsettings reset $I icon-theme; gsettings set $S sources "$K"; gsettings set $S current 0; sleep 2
echo "  restored: gtk $(gsettings get $I gtk-theme) icons $(gsettings get $I icon-theme) sources $(gsettings get $S sources); pid $(pidof indicator-keyboard-service)"
ls $TAG-*.png | wc -l
