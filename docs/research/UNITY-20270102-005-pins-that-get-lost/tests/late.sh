#!/bin/bash
# late.sh path|drive|unpin - target: a pin of a launcher file on a drive that is mounted only after the login; a pinned drive that is missing at the login and plugged in later; what the person takes out
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K=com.canonical.Unity.Launcher; M=/media/p9late
fav() { bash s.sh gsettings get $K favorites | tr -d "'[] " | sed 's/application:\/\///g; s/unity:\/\///g; s/\.desktop//g'; }; say() { echo "$(date -u +%T) $1: $(fav)"; }
set5() { bash s.sh gsettings set $K favorites "$(sed "s#'application://firefox_firefox.desktop'#&, '$1'#" fav.005)"; sleep 2; }
login() { S systemctl restart lightdm; sleep 75; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; }
move() { S python3 press.py 32 ${1:-298} 2700 0,0 0,0 0,0 0,-20 0,-50 0,-80 0,-118 0,-118 0,-118; sleep 3; }
echo "== $1 plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
case $1 in
path) truncate -s 8M p9late.img; mkfs.ext4 -q p9late.img; S mkdir -p $M; S mount -o loop p9late.img $M; printf '[Desktop Entry]\nType=Application\nName=P9 late\nExec=xterm -T p9late\nIcon=gnome-calculator\n' > /tmp/p9late.desktop; S install -m 755 /tmp/p9late.desktop $M/p9late.desktop; grep -c '^Exec=xterm' $M/p9late.desktop; set5 "application://$M/p9late.desktop"; say "pinned"; S umount $M; login; say "login, drive not mounted"; move; say "another icon moved"; S mount -o loop p9late.img $M; sleep 2; move; say "mounted, another icon moved"; login; say "next login, mounted"; touch /tmp/p9shot;;
pathend) S umount $M; S rmdir $M; rm -f p9late.img;;
drive) bash luks.sh up > /dev/null 2>&1; L=$(cat /tmp/p9loop); sleep 2; move ${2:-416}; say "drive's icon moved up, so pinned"; S losetup -d $L; sleep 4; say "unplugged"; move 180; say "another icon moved"; L=$(S losetup -f --show p9luks.img); echo $L > /tmp/p9loop; sleep 5; say "plugged in again"; move 239; say "another icon moved";;
driveend) S losetup -d $(cat /tmp/p9loop); rm -f p9luks.img p9key;;
unpin) say before; S python3 press.py 32 ${2:-298} 3000 0,0 0,0 0,0 0,15 0,50 0,200 0,400 0,470 0,470 0,470; sleep 3; say "one icon dragged to the trash";;
esac
echo "compiz $(ps -C compiz -o pid= | tr -d ' '); crash files $(ls /var/crash | grep -c compiz)"
