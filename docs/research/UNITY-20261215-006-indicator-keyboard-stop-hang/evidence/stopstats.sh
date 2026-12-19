#!/bin/bash
# stopstats.sh SINCE - UNITY-20261215-006: from the user journal, each "Stopping" -> "Stopped" of
# indicator-keyboard.service since SINCE (local time), with its duration; prints count, max and any >2 s or timeout.
SINCE=${1:?since}
journalctl --user -b --no-pager -o short-unix --since "$SINCE" -u indicator-keyboard.service \
 | awk '/Stopping indicator-keyboard/{a=$1} /timed out|Killing/{to++} /Stopped indicator-keyboard/{ if (a) { d=$1-a; n++; if (d>max) max=d; if (d>2) slow++; a=0 } }
        END { printf "stops %d, max %.3f s, >2 s %d, timeouts %d\n", n, max, slow, to }'
