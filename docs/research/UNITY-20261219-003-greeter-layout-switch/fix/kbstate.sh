#!/bin/bash
# kbstate.sh ru|us - UNITY-20261219-003 on target2 (as mike over ssh): switch the system keyboard state between the
# Russian-install state (ru-install.sh: us,ru + grp:alt_shift_toggle, 00-keyboard.conf, session sources us+ru) and a
# plain single-layout us system (XKBLAYOUT=us, no options, no 00-keyboard.conf, session sources us). Takes effect for
# new X servers; for the session after the next login. Prints the result.
set -u
case ${1:?ru|us} in
  ru) bash /home/mike/p1/ru-install.sh ;;
  us)
    sudo sed -i -e 's/^XKBLAYOUT=.*/XKBLAYOUT="us"/' -e 's/^XKBVARIANT=.*/XKBVARIANT=""/' -e 's/^XKBOPTIONS=.*/XKBOPTIONS=""/' /etc/default/keyboard
    sudo rm -f /etc/X11/xorg.conf.d/00-keyboard.conf
    cp=$(pgrep -u mike -x compiz | head -1)
    [ -n "$cp" ] && export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DBUS_SESSION_BUS_ADDRESS)=') && gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us')]"
    echo "== kbstate us $(date -u +%FT%TZ)"; grep -E '^XKB' /etc/default/keyboard | sed 's/^/  /'
    echo "  00-keyboard.conf: $(ls /etc/X11/xorg.conf.d/00-keyboard.conf 2>/dev/null || echo none)"
    [ -n "$cp" ] && echo "  session sources: $(gsettings get org.gnome.desktop.input-sources sources)" ;;
esac
