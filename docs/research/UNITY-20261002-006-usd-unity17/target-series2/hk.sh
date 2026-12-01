#!/bin/bash
# hk.sh STEP LABEL - UNITY-20261002-006 housekeeping stop/start checks on target-desktop (as mike over ssh).
# Appends to ~/u17/hk-LABEL.txt. Counts GLib assertion lines ("...: assertion '...' failed"; journald keeps them
# without the word CRITICAL) of unity-settings-daemon in the journal per step
# and looks for "already initialized" (gsd_ldsm_setup returning early).
#   cycles N    : housekeeping active false/true N times, 3 s apart
#   stop        : active false        start : active true
#   lowdisk-up  : a 64 MiB vfat image, loop-mounted at /media/$USER/u17low (uid mike), filled to ~99 %; waits up to 90 s for
#                 the disk space notification (Notify on the session bus, recorded with dbus-monitor)
#   lowdisk-down: unmount and detach the image
set -u
step=$1; label=$2; n=${3:-5}
o=~/u17/hk-$label.txt; mkdir -p ~/u17
c=$(pgrep -nx compiz)
export $(tr '\0' '\n' < /proc/$c/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
K=com.canonical.unity.settings-daemon.plugins.housekeeping
t0=$(date '+%F %T')
echo "== $step ($label) at $(date +%T); u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon) pid $(pgrep -x unity-settings-)" >> $o
case $step in
  cycles) for i in $(seq $n); do gsettings set $K active false; sleep 3; gsettings set $K active true; sleep 3; done ;;
  stop)   gsettings set $K active false; sleep 3 ;;
  start)  gsettings set $K active true; sleep 4 ;;
  lowdisk-up)
    img=~/u17/low.img; rm -f -- "${img:?}"; truncate -s 64M $img; mkfs.vfat -n U17LOW $img > /dev/null
    dev=$(sudo losetup -f --show $img); sudo mkdir -p /media/$USER/u17low
    sudo mount -o uid=$(id -u),gid=$(id -g) $dev /media/$USER/u17low
    dd if=/dev/zero of=/media/$USER/u17low/fill bs=1M count=200 status=none 2> /dev/null; sync
    echo "mounted $dev: $(df -h /media/$USER/u17low | tail -1)" >> $o
    dbus-monitor --session "interface='org.freedesktop.Notifications',member='Notify'" > ~/u17/hk-notify-$label.log 2>&1 & m=$!
    for i in $(seq 90); do grep -q "Notify" ~/u17/hk-notify-$label.log && break; sleep 1; done
    sleep 2; kill $m 2> /dev/null
    echo "notification after ${i} s: $(grep -A3 'member=Notify' ~/u17/hk-notify-$label.log | grep -E 'string' | head -4 | tr -s ' ' | tr '\n' '|')" >> $o ;;
  lowdisk-down)
    dev=$(findmnt -n -o SOURCE /media/$USER/u17low); sudo umount /media/$USER/u17low; [ -n "$dev" ] && sudo losetup -d $dev
    rm -f -- ~/u17/low.img; echo "unmounted $dev" >> $o ;;
esac
j=$(journalctl --since "$t0" --no-pager -o short-precise | grep "unity-settings-daemon")
echo "u-s-d pid now $(pgrep -x unity-settings-); GLib assertion lines $(echo "$j" | grep -c "assertion '"); already initialized $(echo "$j" | grep -ci 'already initialized')" >> $o
echo "$j" | grep -E "assertion '|already initialized" | head -6 >> $o
tail -1 $o
