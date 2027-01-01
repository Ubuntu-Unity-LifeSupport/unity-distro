#!/bin/sh
# lay.sh SETTER_MODE CHECK_MODE | off - root on the guest: from the next boot on both tools are covered by the stand-in (bind mounts before the login screen). The installed files and the user unit stay as they are.
L=/usr/lib/x86_64-linux-gnu/unity; U=/etc/systemd/system/rows-bind.service
if [ "$1" = off ]; then systemctl disable -q rows-bind.service; rm -f $U /var/tmp/rows-*; systemctl daemon-reload; exit 0; fi
install -d /opt/rows/t /opt/rows/real
for t in compiz-config-profile-setter unity-active-plugins-safety-check; do
  grep -q " $L/$t " /proc/mounts || install -m 755 $L/$t /opt/rows/real/$t
  cp $(dirname "$0")/stub /opt/rows/t/$t; chmod 755 /opt/rows/t/$t
done
echo $1 > /opt/rows/t/compiz-config-profile-setter.mode; echo $2 > /opt/rows/t/unity-active-plugins-safety-check.mode
cp $(dirname "$0")/rows-bind.service $U
systemctl daemon-reload; systemctl enable -q rows-bind.service
