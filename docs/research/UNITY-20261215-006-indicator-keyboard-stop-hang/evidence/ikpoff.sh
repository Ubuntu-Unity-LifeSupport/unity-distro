#!/bin/bash
# ikpoff.sh TAG - UNITY-20261215-006: the last stop of indicator-keyboard.service in the previous boot (its shutdown)
# from the user journal, with its duration and any timeout (C locale).
export LC_ALL=C
echo "== ${1:?tag} previous boot, indicator-keyboard $(dpkg-query -W -f '${Version}' indicator-keyboard)"
journalctl --user -b -1 --no-pager -o short-unix -u indicator-keyboard.service | tail -4 \
 | awk '/Stopping indicator-keyboard/{a=$1} /timed out|Killing/{to++} /Stopped indicator-keyboard/{ if (a) { d=$1-a; a=0 } }
        END { printf "   last stop %.3f s, timeouts %d\n", d, to }'
