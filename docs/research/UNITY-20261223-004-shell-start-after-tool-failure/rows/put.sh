#!/bin/sh
# put.sh old|new SETTER_MODE CHECK_MODE | off - root on the guest: test copies in /opt/rows, a drop-in for the user unit; installed files stay as they are
D=/etc/systemd/user/unity7.service.d; [ "$1" = off ] && { rm -f $D/zz-rows.conf; exit 0; }
H=$(dirname "$0"); install -d /opt/rows/t $D; install -m 755 $H/$1.sh /opt/rows/selector; install -m 755 $H/stub /opt/rows/t/setter; install -m 755 $H/stub /opt/rows/t/check; echo $2 > /opt/rows/t/setter.mode; echo $3 > /opt/rows/t/check.mode
L=/usr/lib/x86_64-linux-gnu/unity
printf '[Service]\nExecStartPre=\nExecStartPre=%s/systemd-prestart-check\nExecStartPre=-%s/unity-lock-guard --kill-retained\nExecStartPre=/opt/rows/selector\n' $L $L > $D/zz-rows.conf; cat $D/zz-rows.conf
