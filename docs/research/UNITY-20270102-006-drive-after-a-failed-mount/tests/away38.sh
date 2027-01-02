#!/bin/bash
# away38.sh - target: the question of the drive open (icon at 32,416, one test drive only), the loop device taken away; three times; compiz goes on
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; C0=$(ps -C compiz -o pid= | tr -d ' ')
q() { for x in $(bash s.sh xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do bash s.sh xprop -id $x WM_CLASS; done | grep -ci '"compiz"'; }
none() { ps -C nemo -o pid= | xargs -r kill; sleep 1; for d in $(ls /dev/mapper/luks-* 2>/dev/null); do S udisksctl unmount -b $(readlink -f $d) > /dev/null 2>&1; done; for l in $(lsblk -rno NAME,FSTYPE | awk '/crypto_LUKS/{print $1}'); do S udisksctl lock -b /dev/$l > /dev/null 2>&1; S losetup -d /dev/$l; done; sleep 2; echo "test drives $(lsblk -rno FSTYPE | grep -c crypto_LUKS)"; }
none
for i in 1 2 3; do bash luks.sh up > /dev/null; L=$(cat /tmp/p9loop); n=0; a=0; while [ "$a" = 0 ] && [ $n -lt 4 ]; do S python3 press.py 32 416 80; sleep 3; a=$(q); n=$((n+1)); done; S losetup -d $L; sleep 4; echo "$(date -u +%T) try $i: presses $n, questions $a, after the drive has gone $(q)"; none; done
echo "compiz before $C0 now $(ps -C compiz -o pid= | tr -d ' ')"; rm -f p9luks.img p9key fav.before
echo "crash files since 08Z:"; ls -l --time-style=+%F_%T /var/crash | awk '$6 > "2027-01-02_10"'
