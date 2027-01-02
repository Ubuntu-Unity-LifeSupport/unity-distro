#!/bin/bash
# drive37.sh up|mounted Y|unmounted Y|down - target: an icon of a drive on the launcher, from a file of 40 MB on a loop device; Y is the icon's height on the screen
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }; w() { bash s.sh python3 kb.py wins | grep -c "P9DISK"; }
echo "== drive $* $(date -u +%FT%TZ) $(dpkg-query -W unity | tr '\t' ' ')"
case $1 in
up) K esc; sleep 1; ps -C nemo,update-notifier -o pid= | xargs -r kill; bash s.sh gio trash --empty; [ -f p9disk.img ] || { truncate -s 40M p9disk.img; mkfs.vfat -n P9DISK p9disk.img > /dev/null; }
  L=$(S losetup -f --show p9disk.img); echo $L > /tmp/p9loop; S mkdir -p /media/mike/P9DISK; S mount -o uid=1000,gid=1000 $L /media/mike/P9DISK; sleep 4; lsblk -o NAME,LABEL,MOUNTPOINT | grep P9;;
mounted) c=0; for i in $(seq 1 10); do b=$(w); S python3 mouse.py 32 "$2"; for x in $(seq 1 15); do [ "$(w)" -gt "$b" ] && break; sleep .2; done; [ "$(w)" -gt "$b" ] && c=$((c+1)); K alt+f4; sleep 3; done; echo "drive by mouse, window closed each time: $c of 10 opened"
  for i in 1 2 3; do ps -C nemo -o pid= | xargs -r kill; sleep 2; S python3 dbl.py 32 "$2"; sleep 5; echo "double click $i: windows of the drive $(w)"; done; ps -C nemo -o pid= | xargs -r kill;;
down) ps -C nemo -o pid= | xargs -r kill; sleep 1; S umount /media/mike/P9DISK; S rmdir /media/mike/P9DISK; S losetup -d "$(cat /tmp/p9loop)"; rm -f p9disk.img; lsblk | grep -c P9;;
esac
