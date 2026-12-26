#!/bin/bash
# testB.sh - builder (UNITY-20261225-005), direction B, test only: lightdm-gtk-greeter built with libxklavier and the "~layout"
# indicator (a drop-in of the greeter's configuration); login and lock rows with system us,ru and with system gb.
cd /home/claude/work/a/1225-005 || exit 1
chk() { echo "-- step $1 $(date -u +%T)"; test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; [ $(date -u +%H%M) -lt 1205 ] || { echo "after 12:05Z, no new row"; exit 5; }; }
F=lightdm-gtk-greeter_2.0.9-0ubuntu3.1+unity1~test1_amd64.deb
SRC='export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus; gsettings set org.gnome.desktop.input-sources sources "[(\"xkb\", \"us\"), (\"xkb\", \"ru\")]"; sleep 2'
# second start: package installed by testB.sh; the first rows were void (idle lock; wrong display read)
timeout 60 scp -q greetrow6.sh lockrow6.sh target:p4/
chk config; ssh target 'sudo mkdir -p /etc/lightdm/lightdm-gtk-greeter.conf.d; printf "[greeter]\nindicators=~host;~spacer;~session;~layout;~language;~a11y;~clock;~power\n" | sudo tee /etc/lightdm/lightdm-gtk-greeter.conf.d/99-test-1225-005.conf; sudo sed -i "s/^XKBLAYOUT=.*/XKBLAYOUT=\"us,ru\"/; s/^XKBOPTIONS=.*/XKBOPTIONS=\"grp:alt_shift_toggle\"/" /etc/default/keyboard; sudo sed -i "s/\"XkbLayout\" \"gb\"/\"XkbLayout\" \"us,ru\"/; s/\"XkbVariant\" \"\"/\"XkbVariant\" \",\"\n        Option \"XkbOptions\" \"grp:alt_shift_toggle\"/" /etc/X11/xorg.conf.d/00-keyboard.conf; cat /etc/X11/xorg.conf.d/00-keyboard.conf | grep Option; grep "^XKB" /etc/default/keyboard | tr "\n" " "'
chk login-usru; timeout 200 ssh target "$SRC; bash ~/p4/greetrow6.sh B1" > rows/testB-login-usru2.txt 2>&1; cut -c1-260 rows/testB-login-usru2.txt
chk lock-usru; timeout 200 ssh target 'bash ~/p4/lockrow6.sh B2 us' > rows/testB-lock-usru2.txt 2>&1; cut -c1-260 rows/testB-lock-usru2.txt
chk system-gb; ssh target 'sudo cp -a /root/keyboard.before-1225-005 /etc/default/keyboard; sudo cp -a /root/00-keyboard.conf.before-1225-005 /etc/X11/xorg.conf.d/00-keyboard.conf; grep "^XKBLAYOUT" /etc/default/keyboard'
chk login-gb; timeout 200 ssh target "$SRC; bash ~/p4/greetrow6.sh B3" > rows/testB-login-gb2.txt 2>&1; cut -c1-260 rows/testB-login-gb2.txt
chk lock-gb; timeout 200 ssh target 'bash ~/p4/lockrow6.sh B4 us' > rows/testB-lock-gb2.txt 2>&1; cut -c1-260 rows/testB-lock-gb2.txt
timeout 60 scp -q "target:p4/B[1-4]-*.xwd" pics/; echo "rows done $(date -u +%T)"
