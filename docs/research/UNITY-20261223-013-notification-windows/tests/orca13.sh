#!/bin/bash
# orca13.sh on|off - target: Orca with its log of speech, one message with two buttons; off: the spoken lines, Orca ended by its PID
case $1 in
on) rm -f /tmp/orca.out; (nohup bash ~/p4/s.sh orca --replace --debug-file=/tmp/orca.out > /dev/null 2>&1 < /dev/null &); sleep 12; bash ~/p4/r13.sh resident 40; sleep 5 ;;
off) grep -h "SPEECH OUTPUT" /tmp/orca.out | sed "s/ {'established.*//" | cut -c1-150; for q in $(ps -C orca -o pid=); do kill $q; done; sleep 2; rm -f /tmp/orca.out; bash ~/p4/s.sh gsettings get org.gnome.desktop.a11y.applications screen-reader-enabled ;;
esac
