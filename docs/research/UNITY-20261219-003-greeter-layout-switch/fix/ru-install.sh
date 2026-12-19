#!/bin/bash
# ru-install.sh - UNITY-20261219-003 on target2 (as mike over ssh): give target2 the keyboard state a Russian
# Ubuntu Unity 26.04 install has, as Calamares writes it (calamares 3.3.14, keyboard module: non-ascii-layouts
# "ru us", SetKeyboardLayoutJob.cpp:282-326):
#   /etc/default/keyboard            XKBLAYOUT="us,ru"  XKBOPTIONS="grp:alt_shift_toggle"
#   /etc/X11/xorg.conf.d/00-keyboard.conf  XkbLayout "us,ru", XkbOptions "grp:alt_shift_toggle"
# and the session's input sources us + ru (the user adds ru in the session; Super+Space is the default switch key).
# Prints the result. Takes effect for the greeter's X server after the next boot.
set -u
sudo sed -i -e 's/^XKBLAYOUT=.*/XKBLAYOUT="us,ru"/' -e 's/^XKBVARIANT=.*/XKBVARIANT=","/' -e 's/^XKBOPTIONS=.*/XKBOPTIONS="grp:alt_shift_toggle"/' /etc/default/keyboard
sudo mkdir -p /etc/X11/xorg.conf.d
printf '%s\n' '# Written by systemd-localed(8) or Calamares, read by systemd-localed and Xorg.' 'Section "InputClass"' \
  '        Identifier "system-keyboard"' '        MatchIsKeyboard "on"' '        Option "XkbLayout" "us,ru"' \
  '        Option "XkbModel" "pc105"' '        Option "XkbVariant" ","' '        Option "XkbOptions" "grp:alt_shift_toggle"' \
  'EndSection' | sudo tee /etc/X11/xorg.conf.d/00-keyboard.conf > /dev/null
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DBUS_SESSION_BUS_ADDRESS)=')
gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('xkb', 'ru')]"
echo "== ru-install $(date -u +%FT%TZ)"; grep -E '^XKB' /etc/default/keyboard | sed 's/^/  /'
grep -E 'Xkb' /etc/X11/xorg.conf.d/00-keyboard.conf | sed 's/^/  /'
echo "  session sources: $(gsettings get org.gnome.desktop.input-sources sources)"
echo "  session switch key: $(gsettings get org.gnome.desktop.wm.keybindings switch-input-source)"
