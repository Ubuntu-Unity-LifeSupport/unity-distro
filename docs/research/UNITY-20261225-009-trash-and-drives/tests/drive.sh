cd ~/p4; export LC_ALL=C.UTF-8
S() { echo 2020 | sudo -S -p "" "$@"; }
[ -f p9disk.img ] || { truncate -s 40M p9disk.img; mkfs.vfat -n P9DISK p9disk.img > /dev/null; }
bash s.sh udisksctl loop-setup -f p9disk.img 2>&1 || S losetup -f --show p9disk.img
sleep 4; bash s.sh gio mount -l | grep -i -A3 "p9\|volume" | head; lsblk -o NAME,LABEL,MOUNTPOINT | grep -i "loop.*P9"
bash s.sh gsettings list-recursively com.canonical.Unity.Devices
