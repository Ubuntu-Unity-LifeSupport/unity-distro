#!/bin/bash
# held.sh login|row N - target: the icon of a drive (loop device) is held with the mouse while the drive is unplugged (loop device detached); N times
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; C() { ps -C compiz -o pid= | tr -d ' '; }
case $1 in
login) S systemctl restart lightdm; sleep 75; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0;;
row) echo "plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"; for i in $(seq "$2"); do bash luks.sh up > /dev/null 2>&1; sleep 3; L=$(cat /tmp/p9loop); c=$(C)
  (S python3 press.py 32 416 7000 0,0 0,0 0,${3:-0} 0,${3:-0} 0,${3:-0} > /dev/null 2>&1; date -u +%T.%N | cut -c1-10 > /tmp/p9rel) & sleep 3.2; t=$(date -u +%T.%N | cut -c1-10); S losetup -d $L; [ "$i" = 1 ] && { sleep 2.6; touch /tmp/p9shot; }; wait; sleep 4
  echo "held, unplugged at $t, let go before $(cat /tmp/p9rel): compiz $c -> $(C)"; rm -f p9luks.img p9key; done; ls -l --time-style=+%F_%T /var/crash | grep compiz; echo "keyboard held $(bash s.sh python3 grab.py)";;
esac
