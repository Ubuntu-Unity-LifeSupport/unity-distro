#!/bin/bash
# last.sh menu|unlock X Y|running|end - target: unpinning by the icon's menu; a running program whose desktop file goes and comes back. Each step alone, can be stopped between them
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K=com.canonical.Unity.Launcher; F=/usr/share/applications/debian-xterm.desktop
fav() { bash s.sh gsettings get $K favorites | tr -d "'[] " | sed 's/application:\/\///g; s/unity:\/\///g; s/\.desktop//g'; }; say() { echo "$(date -u +%T) $1: $(fav); xterm runs $(ps -C xterm -o pid= | wc -l)"; }
pin() { bash s.sh gsettings set $K favorites "$(sed "s#'application://firefox_firefox.desktop'#&, 'application://debian-xterm.desktop'#" fav.005)"; sleep 2; }
move() { S python3 press.py 32 357 2700 0,0 0,0 0,0 0,-20 0,-50 0,-80 0,-118 0,-118 0,-118; sleep 3; }
echo "== $1 plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
case $1 in
menu) pin; say "xterm pinned"; sed 's/(1, 274,/(1, 273,/g' mid.py > right.py; S python3 right.py 32 180; sleep 1;;
menupath) bash s.sh gsettings set $K favorites "$(sed "s#'application://firefox_firefox.desktop'#&, 'application:///usr/share/applications/debian-xterm.desktop'#" fav.005)"; sleep 1; S systemctl restart lightdm; sleep 75; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; say "login, xterm pinned by its full path"; S python3 right.py 32 180; sleep 1;;
login) S systemctl restart lightdm; sleep 75; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; say "next login";;
unlock) S python3 press.py "$2" "$3" 80; sleep 2; say "clicked in the menu"; move; say "another icon moved";;
running) pin; (bash s.sh xterm > /dev/null 2>&1 &); sleep 4; say "pinned and running"; S mv $F $F.away; sleep 9; say "file away for 9 s"; S mv $F.away $F; sleep 4; say "file is back"; move; say "another icon moved"; touch /tmp/p9shot;;
close) ps -C xterm -o pid= | xargs -r kill; sleep 4; say "xterm closed"; (bash s.sh xterm > /dev/null 2>&1 &); sleep 4; say "xterm started again";;
end) ps -C xterm -o pid= | xargs -r kill; bash miss.sh restore | grep same;;
esac
ls $F*; echo "compiz $(ps -C compiz -o pid= | tr -d ' '); crash files $(ls /var/crash | grep -c compiz)"
