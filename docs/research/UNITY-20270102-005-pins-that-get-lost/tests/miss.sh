#!/bin/bash
# miss.sh login|session|restore - target, package: the desktop file of xterm is away (moved by me, as with a program that is removed or lies where the login can't reach it yet) and comes back; is its pin still in the list
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; F=/usr/share/applications/debian-xterm.desktop; K=com.canonical.Unity.Launcher
fav() { bash s.sh gsettings get $K favorites | tr -d "'[] " | sed 's/application:\/\///g; s/unity:\/\///g; s/\.desktop//g'; }
say() { echo "$(date -u +%T) $1: $(fav)"; }
pin() { bash s.sh gsettings set $K favorites "$(sed "s#'application://firefox_firefox.desktop'#&, 'application://debian-xterm.desktop'#" fav.005)"; sleep 2; }
echo "== $1 plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
case $1 in
login) pin; say "xterm pinned"; S systemctl stop lightdm; sleep 3; S mv $F $F.away; S systemctl start lightdm; sleep 75; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; say "after a login without its file"; S mv $F.away $F; sleep 8; say "file is back";
  S systemctl start p4keyd 2>/dev/null; S python3 press.py 32 298 2700 0,0 0,0 0,0 0,-20 0,-50 0,-80 0,-118 0,-118 0,-118; sleep 3; say "another icon moved with the mouse";;
session) pin; say "xterm pinned"; S mv $F $F.away; sleep 9; say "file away for 9 s"; S mv $F.away $F; sleep 4; say "file is back";;
restore) bash s.sh gsettings set $K favorites "$(cat fav.005)"; sleep 2; say "restored"; bash s.sh gsettings set org.gnome.desktop.session idle-delay 300; [ "$(bash s.sh gsettings get $K favorites)" = "$(cat fav.005)" ] && echo "the same as at the start";;
esac
ls $F*; echo "compiz $(ps -C compiz -o pid= | tr -d ' ')"
