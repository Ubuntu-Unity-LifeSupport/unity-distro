#!/bin/bash
# ctl.sh TAG - test machine, as mike, session open (UNITY-20261225-003): what the indicator exports as its panel icon
# for each of three layouts (us = En-1, ru = Ru, gb = En-2) under four icon themes: the session's default (Yaru: all
# names are links to a globe), Adwaita (no such names), ubuntu-mono-dark (real letter files) and the test theme
# p3-links (a real file, a letter-to-letter link, a link to a generic picture). Restores sources and theme.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
S=org.gnome.desktop.input-sources; I=org.gnome.desktop.interface; K=$(gsettings get $S sources)
P=$(pidof indicator-keyboard-service)
echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-keyboard) pid $P, deleted mappings of its binary: $(grep indicator-keyboard-service /proc/$P/maps | grep -c '(deleted)')"
gsettings set $S sources "[('xkb', 'us'), ('xkb', 'ru'), ('xkb', 'gb')]"; sleep 2
for t in default Adwaita ubuntu-mono-dark p3-links; do
  if [ $t = default ]; then gsettings reset $I icon-theme; else gsettings set $I icon-theme $t; fi; sleep 3
  echo "  icon theme $(gsettings get $I icon-theme):"
  for c in 0 1 2; do gsettings set $S current $c; sleep 1.2; echo "    source $c: $(python3 /home/mike/p3/kdump.py 2>/dev/null | head -1 | sed 's/^panel: //' | cut -c1-120)"; done
done
gsettings reset $I icon-theme; gsettings set $S sources "$K"; gsettings set $S current 0; sleep 1
echo "  restored: $(gsettings get $I icon-theme) $(gsettings get $S sources); pid $(pidof indicator-keyboard-service)"
