#!/bin/bash
# series.sh PREFIX N ADDR_CLOSED ADDR_END_PHASE [ADDR_IN_MAIN] - on builder: N reboots of target with the passive probe; one line per session in runs/PREFIX.txt
# Pass rule, fixed before the first row: no abort line; "killed by SIGTERM" or a plain exit of the session manager at a reboot is the normal end.
cd ~/work/a/1222-014; O=runs/$1.txt; prev=
for i in $(seq 1 $2); do
	test ! -e ~/coordinator/PAUSE || { echo "PAUSE file: stopped before row $i" >> $O; exit 0; }
	e=$(( $(date +%s)+420 )); until ssh -o ConnectTimeout=3 target 'pgrep -x compiz >/dev/null && pgrep -x nemo-desktop >/dev/null' 2>/dev/null; do [ $(date +%s) -ge $e ] && { echo "row $i: target did not come back in 7 min; stopped" >> $O; exit 1; }; sleep 3; done
	[ -n "$prev" ] && ssh target "bash c14/after.sh $prev" >> $O 2>&1
	[ -n "$5" ] && [ -n "$prev" ] && ! tail -1 $O | grep -qE "closed handler: [0-9]+ call\(s\), 0 off .* main-thread part: [0-9]+ call\(s\), 0 off .* end_phase: [0-9]+ calls, 0 off .* abort lines 0 \| off-thread warnings 0 " && { echo "row $i: the last session breaks the pass rule; stopped" >> $O; exit 2; }
	sleep 6; t=$1-$(printf %03d $i); ssh target "bash c14/probe.sh $t $3 $4 $5 >/dev/null 2>&1; sleep 1; echo 2020 | sudo -S -p '' systemctl reboot" 2>/dev/null; prev=$t; sleep 25
done
e=$(( $(date +%s)+420 )); until ssh -o ConnectTimeout=3 target 'pgrep -x compiz >/dev/null && pgrep -x nemo-desktop >/dev/null' 2>/dev/null || [ $(date +%s) -ge $e ]; do sleep 3; done
ssh target "bash c14/after.sh $prev" >> $O 2>&1; echo "series $1 ended $(date -u +%FT%TZ)" >> $O
