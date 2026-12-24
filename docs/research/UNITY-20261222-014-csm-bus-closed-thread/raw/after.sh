#!/bin/bash
# after.sh TAG - as mike after the next boot: what the probe of the previous boot saw, and the previous boot's end
export LC_ALL=C; O=/home/mike/c14/$1.probe; H=$(cat $O.head 2>/dev/null); P=$(echo "$H" | grep -oE "manager pid [0-9]+" | grep -oE "[0-9]+")
# trace lines: "  COMM-TID  (TGID) [cpu] flags time: event: (addr)"
# the thread is the main one when its id is the manager's pid (taken before the reboot); the trace's own TGID column is
# empty ("-------") for a task's first event, so it is not used
cl() { grep -E ": $1:" $O 2>/dev/null | sed -E 's/^ *(.*)-([0-9]+) +\( *([0-9-]+)\).*/\1|\2|\3/'; }
c=$(cl closed | grep -c .); co=$(cl closed | awk -F'|' -v p=$P '$2!=p' | grep -c .); e=$(cl end_phase | grep -c .); eo=$(cl end_phase | awk -F'|' -v p=$P '$2!=p' | grep -c .)
J=$(journalctl -b -1 --no-pager -o cat 2>/dev/null | grep -cE "phase_num_to_name: code should not be reached|start_phase: code should not be reached"); W=$(journalctl -b -1 --no-pager -o cat 2>/dev/null | grep -c "closed in another thread"); T=$(journalctl -b -1 --no-pager -o cat 2>/dev/null | grep -c "WARNING.*ended from outside")
m=$(cl inmain | grep -c .); mo=$(cl inmain | awk -F'|' -v p=$P '$2!=p' | grep -c .)
echo "$H | closed handler: $c call(s), $co off the main thread [$(cl closed | head -2 | tr '\n' ' ')] | main-thread part: $m call(s), $mo off the main thread | end_phase: $e calls, $eo off the main thread | abort lines $J | off-thread warnings $W | 'ended from outside' lines $T"
