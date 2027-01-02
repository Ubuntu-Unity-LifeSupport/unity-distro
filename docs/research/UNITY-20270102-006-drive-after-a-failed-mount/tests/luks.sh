#!/bin/bash
# luks.sh up|click Y|wins|down - target: a drive with a password, from a file of 60 MB on a loop device (password p9test), its icon on the launcher
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8
W() { bash s.sh python3 kb.py wins | sed 's/^..//' | grep -v '^"unity-\|^"Hud\|Xdnd\|Рабочий стол' | paste -sd'|'; }
echo "== $* $(date -u +%T.%N | cut -c1-10) $(dpkg-query -W unity | cut -f2 | sed 's/.*+/+/')"
case $1 in
up) truncate -s 60M p9luks.img; printf p9test > p9key; S cryptsetup luksFormat -q --pbkdf pbkdf2 --pbkdf-force-iterations 1000 --key-file /home/mike/p4/p9key p9luks.img; L=$(S losetup -f --show p9luks.img); echo $L > /tmp/p9loop; S cryptsetup open --key-file /home/mike/p4/p9key $L p9x; S mkfs.vfat -n P9SECRET /dev/mapper/p9x >/dev/null; S cryptsetup close p9x; sleep 4; lsblk -o NAME,FSTYPE,LABEL | grep -i "crypto"; bash s.sh gio mount -l | grep -i -A2 "volume" | head -8;;
click) S python3 mouse.py 32 "$2"; sleep 4; echo "windows: $(W)";;
wins) echo "windows: $(W)";;
down) ps -C nemo -o pid= | xargs -r kill; sleep 1; m=$(lsblk -rno MOUNTPOINT,LABEL | awk '/P9SECRET/{print $1}'); [ -n "$m" ] && S umount "$m"; for x in $(ls /dev/mapper | grep -i "luks-\|p9x"); do S cryptsetup close $x; done; S losetup -d "$(cat /tmp/p9loop)"; rm -f p9luks.img p9key; lsblk | grep -ci "crypt\|p9"; losetup -a | grep -c p9;;
esac
