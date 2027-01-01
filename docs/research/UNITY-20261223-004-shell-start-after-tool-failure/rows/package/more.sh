#!/bin/bash
# more.sh - guest: what state.sh does not show: starts of the two tools in this boot, whether the stand-in covers them, the package, the console and the sessions on the seat
B=$(cat /proc/sys/kernel/random/boot_id)
for t in compiz-config-profile-setter unity-active-plugins-safety-check; do
  echo "$t: started $(cat /var/tmp/rows-$t-$B 2>/dev/null | wc -l), covered $(grep -c "/$t " /proc/mounts), mode $(cat /opt/rows/t/$t.mode 2>/dev/null)"
done
echo "unity $(dpkg-query -W -f '${Version}' unity), selector $(md5sum /usr/lib/x86_64-linux-gnu/unity/compiz-profile-selector | cut -c1-8), console $(cat /sys/class/tty/tty0/active)"
loginctl list-sessions --no-legend | grep seat0
echo 2020 | sudo -S -p "" journalctl -b --no-pager -o short-precise _UID=1000 | grep -E "failed \([0-9]+\)|Control process exited|Dependency failed|logout" | cut -c1-170 | head -12
